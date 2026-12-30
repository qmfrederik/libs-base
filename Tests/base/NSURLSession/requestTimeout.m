/* The timeout of a request limits how long it may go without receiving
 * anything, not how long it may take altogether.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION && __has_feature(blocks)

#import "Helpers/HTTPServer.h"
#import "NSRunLoop+TimeOutAdditions.h"

/* Answers after a delay, either with OK or with a redirect to next. */
@interface Slow : NSObject
{
@public
  NSTimeInterval	delay;
  NSString		*next;
}
- (NSData *)responseForRequest: (NSURLRequest *)request;
@end

@implementation Slow
- (NSData *)responseForRequest: (NSURLRequest *)request
{
  NSString	*s = @"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n";

  [NSThread sleepForTimeInterval: delay];
  if (next != nil)
    {
      s = [NSString stringWithFormat: @"HTTP/1.1 302 Found\r\n"
	@"Location: %@\r\nContent-Length: 0\r\n\r\n", next];
    }
  return [s dataUsingEncoding: NSASCIIStringEncoding];
}
@end

@interface Delegate : NSObject
{
@public
  BOOL		done;
  NSError	*error;
}
@end

@implementation Delegate
- (void) URLSession: (NSURLSession *)session
	       task: (NSURLSessionTask *)task
didCompleteWithError: (NSError *)e
{
  error = [e retain];
  done = YES;
}
@end

static id
route(Class routeClass, NSString *path, NSTimeInterval delay, NSString *next)
{
  Slow	*slow = AUTORELEASE([Slow new]);

  slow->delay = delay;
  slow->next = next;
  return [routeClass routeWithURL: [NSURL URLWithString: path]
			   method: @"GET"
			   target: slow
			 selector: @selector(responseForRequest:)];
}

/* Returns the error of the request, and how long it took. */
static NSError *
load(NSURLSession *session, NSURLRequest *request, NSTimeInterval *taken)
{
  __block BOOL		done = NO;
  __block NSError	*error = nil;
  NSDate		*start = [NSDate date];
  NSDate		*deadline;

  [[session dataTaskWithRequest: request
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *e) {
      error = [e retain];
      done = YES;
    }] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 15];
  while (NO == done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  *taken = -[start timeIntervalSinceNow];
  return [error autorelease];
}

int
main(void)
{
  ENTER_POOL
  NSBundle			*bundle;
  Class				routeClass;
  HTTPServer			*server;
  NSString			*base;
  NSMutableURLRequest		*request;
  NSURLSessionConfiguration	*configuration;
  NSURLSession			*session;
  Delegate			*delegate;
  NSDate			*deadline;
  NSTimeInterval		taken;
  NSError			*error;

  bundle = [NSBundle bundleWithPath: [[[NSFileManager defaultManager]
    currentDirectoryPath]
    stringByAppendingPathComponent: @"Helpers/HTTPServer.bundle"]];
  if (NO == [bundle load])
    {
      [NSException raise: NSInternalInconsistencyException
		  format: @"failed to load HTTPServer.bundle"];
    }
  routeClass = [bundle classNamed: @"Route"];
  server = [[[bundle principalClass] alloc] initWithPort: 0 routes:
    [NSArray arrayWithObjects:
      route(routeClass, @"/slow", 4.0, nil),
      route(routeClass, @"/step1", 0.6, @"/step2"),
      route(routeClass, @"/step2", 0.6, @"/step3"),
      route(routeClass, @"/step3", 0.6, nil),
      nil]];
  [server resume];
  base = [NSString stringWithFormat: @"http://127.0.0.1:%ld",
    (long)[server port]];

  request = [NSMutableURLRequest requestWithURL:
    [NSURL URLWithString: [base stringByAppendingString: @"/slow"]]];
  [request setTimeoutInterval: 1.0];
  error = load([NSURLSession sharedSession], request, &taken);
  PASS([[error domain] isEqualToString: NSURLErrorDomain]
    && [error code] == NSURLErrorTimedOut && taken < 3.0,
    "a request times out after its timeout interval")

  delegate = AUTORELEASE([Delegate new]);
  session = [NSURLSession sessionWithConfiguration:
    [NSURLSessionConfiguration defaultSessionConfiguration]
    delegate: (id<NSURLSessionDelegate>)delegate
    delegateQueue: nil];
  [[session dataTaskWithRequest: request] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 3];
  while (NO == delegate->done
    && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  PASS([delegate->error code] == NSURLErrorTimedOut,
    "a delegate is told of the time out")
  [delegate->error release];
  [session finishTasksAndInvalidate];

  configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
  [configuration setTimeoutIntervalForRequest: 1.0];
  session = [NSURLSession sessionWithConfiguration: configuration];
  error = load(session,
    [NSURLRequest requestWithURL: [request URL]], &taken);
  PASS([error code] == NSURLErrorTimedOut && taken < 3.0,
    "the timeout interval of the configuration is used")
  [session finishTasksAndInvalidate];

  [request setURL:
    [NSURL URLWithString: [base stringByAppendingString: @"/step1"]]];
  [request setTimeoutInterval: 1.0];
  error = load([NSURLSession sharedSession], request, &taken);
  PASS(nil == error && taken > 1.5,
    "a request which keeps receiving may take longer than the timeout")

  [server suspend];
  [server release];
  LEAVE_POOL
  return 0;
}

#else

int
main(void)
{
  START_SET("request timeout")
  SKIP("needs NSURLSession and blocks")
  END_SET("request timeout")
  return 0;
}

#endif
