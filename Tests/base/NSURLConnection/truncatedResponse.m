/**
 *  A response which ends before the length it announced is an error.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

/* Answers each request with a canned response, chosen by the path, and
 * then closes the connection.
 */
@interface TruncatingServer : NSObject
{
  NSFileHandle	*listener;
}
- (NSString*) port;
- (void) run: (id)unused;
@end

@implementation TruncatingServer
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
  NSString	*request;
  NSString	*path;
  NSDictionary	*responses;
  NSString	*response;
  NSArray	*words;

  h = [[n userInfo] objectForKey: NSFileHandleNotificationFileHandleItem];
  [listener acceptConnectionInBackgroundAndNotify];
  request = AUTORELEASE([[NSString alloc] initWithData: [h availableData]
					      encoding: NSISOLatin1StringEncoding]);
  words = [request componentsSeparatedByString: @" "];
  path = [words count] > 1 ? [words objectAtIndex: 1] : nil;

  responses = [NSDictionary dictionaryWithObjectsAndKeys:
    @"Content-Length: 3\r\n\r\nabc", @"/complete",
    @"Transfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n0\r\n\r\n", @"/chunked",
    @"Transfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n0\r\n"
      @"X-Trailer: 1\r\n\r\n", @"/trailer",
    @"Connection: close\r\n\r\nabc", @"/until-close",
    @"Content-Length: 10\r\n\r\nabc", @"/short-body",
    @"Content-Length: 10\r\n\r\n", @"/no-body",
    @"Transfer-Encoding: chunked\r\n\r\n10\r\nabc", @"/truncated-chunk",
    @"Transfer-Encoding: chunked\r\n\r\n3\r\nabc\r\n", @"/no-last-chunk",
    @"Content-Le", @"/truncated-header",
    nil];
  response = [@"HTTP/1.1 200 OK\r\n" stringByAppendingString:
    [responses objectForKey: path]];
  [h writeData: [response dataUsingEncoding: NSISOLatin1StringEncoding]];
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

static NSMutableURLRequest *
request(NSString *port, NSString *path)
{
  NSMutableURLRequest	*r;

  r = [NSMutableURLRequest requestWithURL: [NSURL URLWithString:
    [NSString stringWithFormat: @"http://127.0.0.1:%@%@", port, path]]];
  [r setTimeoutInterval: 5.0];
  [r setHTTPShouldHandleCookies: NO];
  return r;
}

int
main()
{
  START_SET("truncated response")
    TruncatingServer	*server = AUTORELEASE([TruncatingServer new]);
    NSString		*good[]
      = { @"/complete", @"/chunked", @"/trailer", @"/until-close" };
    NSString		*bad[] = { @"/short-body", @"/no-body",
      @"/truncated-chunk", @"/no-last-chunk", @"/truncated-header" };
    NSMutableURLRequest	*r;
    NSURLResponse	*response;
    NSError		*error;
    NSData		*data;
    NSData		*abc = [@"abc" dataUsingEncoding: NSASCIIStringEncoding];
    NSString		*port;
    unsigned		i;

    [NSThread detachNewThreadSelector: @selector(run:)
			     toTarget: server
			   withObject: nil];
    [NSThread sleepForTimeInterval: 0.2];
    port = [server port];

    for (i = 0; i < sizeof(good) / sizeof(*good); i++)
      {
	error = nil;
	data = [NSURLConnection sendSynchronousRequest: request(port, good[i])
				     returningResponse: &response
						 error: &error];
	PASS([data isEqual: abc] && error == nil,
	  "NSURLConnection loads %s", [good[i] UTF8String]);
      }
    for (i = 0; i < sizeof(bad) / sizeof(*bad); i++)
      {
	error = nil;
	data = [NSURLConnection sendSynchronousRequest: request(port, bad[i])
				     returningResponse: &response
						 error: &error];
	PASS(data == nil && error != nil,
	  "NSURLConnection fails for %s", [bad[i] UTF8String]);
      }

    r = request(port, @"/no-body");
    [r setHTTPMethod: @"HEAD"];
    error = nil;
    response = nil;
    data = [NSURLConnection sendSynchronousRequest: r
				 returningResponse: &response
					     error: &error];
    PASS(response != nil && [data length] == 0 && error == nil,
      "NSURLConnection does not expect a body after HEAD");

#if GS_HAVE_NSURLSESSION && __has_feature(blocks)
    for (i = 0; i < 3; i++)
      {
	NSString		*path = bad[i + 1];
	__block NSData		*body = nil;
	__block NSError		*failure = nil;
	__block BOOL		done = NO;
	NSURLSessionDataTask	*task;
	NSDate			*limit;

	if (i == 0) path = bad[0];
	task = [[NSURLSession sharedSession]
	  dataTaskWithRequest: request(port, path)
	  completionHandler: ^(NSData *d, NSURLResponse *res, NSError *e) {
	    body = RETAIN(d);
	    failure = RETAIN(e);
	    done = YES;
	  }];
	[task resume];
	limit = [NSDate dateWithTimeIntervalSinceNow: 10.0];
	while (NO == done && [limit timeIntervalSinceNow] > 0.0)
	  {
	    [NSThread sleepForTimeInterval: 0.05];
	  }
	PASS(done && body == nil && failure != nil,
	  "NSURLSession fails for %s", [path UTF8String]);
	PASS_EQUAL([failure domain], NSURLErrorDomain,
	  "the error is a URL loading error");
	PASS([failure code] == NSURLErrorNetworkConnectionLost,
	  "the error is that the connection was lost");
	RELEASE(body);
	RELEASE(failure);
      }
    {
      __block NSURL		*location = nil;
      __block BOOL		done = NO;
      NSURLSessionDownloadTask	*task;
      NSDate			*limit;

      task = [[NSURLSession sharedSession]
	downloadTaskWithRequest: request(port, @"/short-body")
	completionHandler: ^(NSURL *l, NSURLResponse *res, NSError *e) {
	  location = RETAIN(l);
	  done = YES;
	}];
      [task resume];
      limit = [NSDate dateWithTimeIntervalSinceNow: 10.0];
      while (NO == done && [limit timeIntervalSinceNow] > 0.0)
	{
	  [NSThread sleepForTimeInterval: 0.05];
	}
      PASS(done && location == nil,
	"NSURLSession does not hand out a truncated download");
      RELEASE(location);
    }
#endif
  END_SET("truncated response")
  return 0;
}
