/**
 *  The Authorization and Cookie header fields of a request are not sent
 *  to another host when the request is redirected.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

/* Redirects according to the requested path, and answers GET /echo with
 * the text of the request.
 */
@interface CredentialServer : NSObject
{
  NSFileHandle	*listener;
  NSFileHandle	*other;
}
- (NSString*) port;
- (void) run: (id)unused;
@end

@implementation CredentialServer
- (id) init
{
  if ((self = [super init]) != nil)
    {
      listener = RETAIN([NSFileHandle fileHandleAsServerAtAddress: @"127.0.0.1"
							  service: @"0"
							 protocol: @"tcp"]);
      other = RETAIN([NSFileHandle fileHandleAsServerAtAddress: @"127.0.0.1"
						       service: @"0"
						      protocol: @"tcp"]);
    }
  return self;
}

- (NSString*) port
{
  return [listener socketLocalService];
}

- (void) accepted: (NSNotification*)n
{
  NSFileHandle	*h;
  NSString	*request;
  NSString	*location = nil;
  NSString	*response;

  h = [[n userInfo] objectForKey: NSFileHandleNotificationFileHandleItem];
  [[n object] acceptConnectionInBackgroundAndNotify];
  request = AUTORELEASE([[NSString alloc] initWithData: [h availableData]
					      encoding: NSISOLatin1StringEncoding]);
  if ([request hasPrefix: @"GET /same-host "])
    {
      location = @"/echo";
    }
  else if ([request hasPrefix: @"GET /other-host "])
    {
      location = [NSString stringWithFormat: @"http://localhost:%@/echo",
	[self port]];
    }
  else if ([request hasPrefix: @"GET /other-port "])
    {
      location = [NSString stringWithFormat: @"http://127.0.0.1:%@/echo",
	[other socketLocalService]];
    }

  if (location)
    {
      response = [NSString stringWithFormat: @"HTTP/1.1 302 Found\r\n"
	@"Location: %@\r\nContent-Length: 0\r\nConnection: close\r\n\r\n",
	location];
    }
  else
    {
      response = [NSString stringWithFormat: @"HTTP/1.1 200 OK\r\n"
	@"Content-Type: text/plain\r\nContent-Length: %u\r\n"
	@"Connection: close\r\n\r\n%@", (unsigned)[request length], request];
    }
  [h writeData: [response dataUsingEncoding: NSISOLatin1StringEncoding]];
  [h closeFile];
}

- (void) run: (id)unused
{
  ENTER_POOL
  [[NSNotificationCenter defaultCenter] addObserver: self
    selector: @selector(accepted:)
    name: NSFileHandleConnectionAcceptedNotification
    object: nil];
  [listener acceptConnectionInBackgroundAndNotify];
  [other acceptConnectionInBackgroundAndNotify];
  [[NSRunLoop currentRunLoop] runUntilDate:
    [NSDate dateWithTimeIntervalSinceNow: 60.0]];
  LEAVE_POOL
}
@end

/* Returns the request which reached the end of any redirection.
 */
static NSString *
received(NSString *port, NSString *path)
{
  NSMutableURLRequest	*request;
  NSURLResponse		*response = nil;
  NSData		*data;

  request = [NSMutableURLRequest requestWithURL: [NSURL URLWithString:
    [NSString stringWithFormat: @"http://127.0.0.1:%@%@", port, path]]];
  [request setTimeoutInterval: 5.0];
  [request setHTTPShouldHandleCookies: NO];
  [request setValue: @"Bearer test-token" forHTTPHeaderField: @"Authorization"];
  [request setValue: @"session=test-cookie" forHTTPHeaderField: @"Cookie"];
  [request setValue: @"plain" forHTTPHeaderField: @"X-Test"];
  data = [NSURLConnection sendSynchronousRequest: request
			       returningResponse: &response
					   error: NULL];
  return AUTORELEASE([[NSString alloc] initWithData: data
					   encoding: NSISOLatin1StringEncoding]);
}

int
main()
{
  START_SET("redirect credentials")
    CredentialServer	*server = AUTORELEASE([CredentialServer new]);
    NSString		*paths[] = { @"/other-host", @"/other-port" };
    NSString		*r;
    int			i;

    [NSThread detachNewThreadSelector: @selector(run:)
			     toTarget: server
			   withObject: nil];
    [NSThread sleepForTimeInterval: 0.2];

    r = received([server port], @"/same-host");
    PASS([r rangeOfString: @"test-token"].length > 0
      && [r rangeOfString: @"test-cookie"].length > 0,
      "credentials are kept on a redirect to the same host");

    for (i = 0; i < 2; i++)
      {
	const char	*what = [paths[i] UTF8String];

	r = received([server port], paths[i]);
	PASS([r rangeOfString: @"X-Test: plain"].length > 0,
	  "%s is followed with other header fields", what);
	PASS([r length] > 0 && [r rangeOfString: @"test-token"].length == 0,
	  "%s does not send Authorization", what);
	PASS([r length] > 0 && [r rangeOfString: @"test-cookie"].length == 0,
	  "%s does not send Cookie", what);
      }
  END_SET("redirect credentials")
  return 0;
}
