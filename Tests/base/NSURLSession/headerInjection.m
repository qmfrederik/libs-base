/**
 *  A line break in a header field or in the method of a request does not
 *  add another header to the request which is sent.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION && __has_feature(blocks)

/* Answers each request with the text of the request itself.
 */
@interface EchoServer : NSObject
{
  NSFileHandle	*listener;
}
- (NSString*) port;
- (void) run: (id)unused;
@end

@implementation EchoServer
- (id) init
{
  if ((self = [super init]) != nil)
    {
      listener = RETAIN([NSFileHandle fileHandleAsServerAtAddress: @"127.0.0.1"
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
  NSData	*request;
  NSString	*head;

  h = [[n userInfo] objectForKey: NSFileHandleNotificationFileHandleItem];
  [listener acceptConnectionInBackgroundAndNotify];
  request = [h availableData];
  head = [NSString stringWithFormat: @"HTTP/1.1 200 OK\r\n"
    @"Content-Type: text/plain\r\nContent-Length: %u\r\n"
    @"Connection: close\r\n\r\n", (unsigned)[request length]];
  [h writeData: [head dataUsingEncoding: NSISOLatin1StringEncoding]];
  [h writeData: request];
  [h closeFile];
}

- (void) run: (id)unused
{
  ENTER_POOL
  [[NSNotificationCenter defaultCenter] addObserver: self
    selector: @selector(accepted:)
    name: NSFileHandleConnectionAcceptedNotification
    object: listener];
  [listener acceptConnectionInBackgroundAndNotify];
  [[NSRunLoop currentRunLoop] runUntilDate:
    [NSDate dateWithTimeIntervalSinceNow: 60.0]];
  LEAVE_POOL
}
@end

/* Returns the lines of the request which reached the server.
 */
static NSArray *
sent(NSURLRequest *request, BOOL useSession)
{
  __block NSData	*data = nil;
  __block BOOL		done = NO;
  NSString		*text;

  if (useSession)
    {
      NSURLSessionDataTask	*task;
      NSDate			*limit;

      task = [[NSURLSession sharedSession] dataTaskWithRequest: request
	completionHandler: ^(NSData *d, NSURLResponse *r, NSError *e) {
	  data = RETAIN(d);
	  done = YES;
	}];
      [task resume];
      limit = [NSDate dateWithTimeIntervalSinceNow: 10.0];
      while (NO == done && [limit timeIntervalSinceNow] > 0.0)
	{
	  [NSThread sleepForTimeInterval: 0.05];
	}
      AUTORELEASE(data);
    }
  else
    {
      NSURLResponse	*response = nil;

      data = [NSURLConnection sendSynchronousRequest: request
				   returningResponse: &response
					       error: NULL];
    }
  text = AUTORELEASE([[NSString alloc] initWithData: data
					   encoding: NSISOLatin1StringEncoding]);
  return [text componentsSeparatedByString: @"\r\n"];
}

int
main()
{
  START_SET("header injection")
    EchoServer	*server = AUTORELEASE([EchoServer new]);
    NSURL	*url;
    int		i;

    [NSThread detachNewThreadSelector: @selector(run:)
			     toTarget: server
			   withObject: nil];
    [NSThread sleepForTimeInterval: 0.2];
    url = [NSURL URLWithString:
      [NSString stringWithFormat: @"http://127.0.0.1:%@/", [server port]]];

    for (i = 0; i < 2; i++)
      {
	const char		*api = i ? "NSURLConnection" : "NSURLSession";
	NSMutableURLRequest	*r;
	NSArray			*lines;

	r = [NSMutableURLRequest requestWithURL: url];
	[r setTimeoutInterval: 5.0];
	[r setValue: @"plain" forHTTPHeaderField: @"X-Test"];
	lines = sent(r, i == 0);
	PASS([lines containsObject: @"X-Test: plain"],
	  "%s sends an ordinary value", api);

	[r setValue: @"a\r\nX-Injected: yes" forHTTPHeaderField: @"X-Test"];
	lines = sent(r, i == 0);
	PASS([lines count] > 1 && ![lines containsObject: @"X-Injected: yes"],
	  "%s does not add a header from a value", api);

	[r setValue: @"a\nX-Injected: yes" forHTTPHeaderField: @"X-Test"];
	lines = sent(r, i == 0);
	PASS(![[lines componentsJoinedByString: @"\r\n"]
	  containsString: @"\nX-Injected: yes"],
	  "%s does not add a line from a value with a bare LF", api);

	[r setValue: nil forHTTPHeaderField: @"X-Test"];
	[r setValue: @"v" forHTTPHeaderField: @"X-Name\r\nX-Injected: yes\r\nA"];
	lines = sent(r, i == 0);
	PASS([lines count] > 1 && ![lines containsObject: @"X-Injected: yes"],
	  "%s does not add a header from a field name", api);

	r = [NSMutableURLRequest requestWithURL: url];
	[r setTimeoutInterval: 5.0];
	[r setHTTPMethod: @"GET / HTTP/1.1\r\nX-Injected: yes\r\nX-Rest:"];
	lines = sent(r, i == 0);
	PASS(![lines containsObject: @"X-Injected: yes"],
	  "%s does not add a header from the method", api);
      }
  END_SET("header injection")
  return 0;
}

#else

int
main()
{
  START_SET("header injection")
    SKIP("NSURLSession or blocks not available")
  END_SET("header injection")
  return 0;
}

#endif
