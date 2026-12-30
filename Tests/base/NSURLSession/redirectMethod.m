/* A POST which is redirected with 301, 302 or 303 is followed with a GET
 * without the body, one redirected with 307 is repeated.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION

#import "Helpers/HTTPServer.h"
#import "NSRunLoop+TimeOutAdditions.h"

/* What the target of the redirects was last sent. */
static NSString	*received = nil;

@interface Target : NSObject
- (NSData *)responseForRequest: (NSURLRequest *)request;
@end

@implementation Target
- (NSData *)responseForRequest: (NSURLRequest *)request
{
  NSString	*type = [request valueForHTTPHeaderField: @"Content-Type"];
  NSString	*body;

  body = [[NSString alloc] initWithData: [request HTTPBody]
			       encoding: NSASCIIStringEncoding];
  ASSIGN(received, ([NSString stringWithFormat: @"%@ '%@' %@",
    [request HTTPMethod], body, type ? type : @"-"]));
  [body release];
  return [@"HTTP/1.1 200 OK\r\nContent-Length: 0\r\n\r\n"
    dataUsingEncoding: NSASCIIStringEncoding];
}
@end

@interface Delegate : NSObject
{
@public
  BOOL		done;
}
@end

@implementation Delegate
- (void) URLSession: (NSURLSession *)session
	       task: (NSURLSessionTask *)task
didCompleteWithError: (NSError *)error
{
  done = YES;
}
- (void) URLSession: (NSURLSession *)session
	       task: (NSURLSessionTask *)task
willRedirectToResponse: (NSHTTPURLResponse *)response
	 newRequest: (NSURLRequest *)request
{
  [task resumeWithRedirectRequest: request];
}
@end

static NSString *
fetchWithDelegate(NSURLRequest *request)
{
  Delegate	*delegate = AUTORELEASE([Delegate new]);
  NSURLSession	*session;
  NSDate	*deadline;

  DESTROY(received);
  session = [NSURLSession sessionWithConfiguration:
    [NSURLSessionConfiguration defaultSessionConfiguration]
    delegate: (id<NSURLSessionDelegate>)delegate
    delegateQueue: nil];
  [[session dataTaskWithRequest: request] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 10];
  while (NO == delegate->done
    && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  [session finishTasksAndInvalidate];
  return received;
}

#if __has_feature(blocks)
static NSString *
fetchWithBlock(NSURLRequest *request)
{
  __block BOOL	done = NO;
  NSDate	*deadline;

  DESTROY(received);
  [[[NSURLSession sharedSession] dataTaskWithRequest: request
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *e) {
      done = YES;
    }] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 10];
  while (NO == done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  return received;
}
#endif

static NSData *
redirect(int status, NSString *location)
{
  NSString	*s;

  s = [NSString stringWithFormat: @"HTTP/1.1 %d Redirect\r\n"
    @"Location: %@\r\nContent-Length: 0\r\n\r\n", status, location];
  return [s dataUsingEncoding: NSASCIIStringEncoding];
}

int
main(void)
{
  ENTER_POOL
  NSBundle		*bundle;
  Class			routeClass;
  HTTPServer		*server;
  NSMutableArray	*routes;
  NSString		*base;
  int			statuses[] = { 301, 302, 303, 307 };
  unsigned		i;

  bundle = [NSBundle bundleWithPath: [[[NSFileManager defaultManager]
    currentDirectoryPath]
    stringByAppendingPathComponent: @"Helpers/HTTPServer.bundle"]];
  if (NO == [bundle load])
    {
      [NSException raise: NSInternalInconsistencyException
		  format: @"failed to load HTTPServer.bundle"];
    }
  routeClass = [bundle classNamed: @"Route"];
  routes = [NSMutableArray arrayWithObject:
    [routeClass routeWithURL: [NSURL URLWithString: @"/target"]
		      method: @"GET"
		      target: AUTORELEASE([Target new])
		    selector: @selector(responseForRequest:)]];
  for (i = 0; i < 4; i++)
    {
      NSString	*path = [NSString stringWithFormat: @"/%d", statuses[i]];

      [routes addObject:
	[routeClass routeWithURL: [NSURL URLWithString: path]
			  method: @"POST"
			response: redirect(statuses[i], @"/target")]];
    }
  /* 303 followed by 307 */
  [routes addObject:
    [routeClass routeWithURL: [NSURL URLWithString: @"/twice"]
		      method: @"POST"
		    response: redirect(303, @"/307")]];
  server = [[[bundle principalClass] alloc] initWithPort: 0 routes: routes];
  [server resume];
  base = [NSString stringWithFormat: @"http://127.0.0.1:%ld",
    (long)[server port]];

  for (i = 0; i < 5; i++)
    {
      NSString			*path;
      NSString			*expect;
      NSMutableURLRequest	*request;
      NSURLResponse		*response;

      path = (i < 4) ? [NSString stringWithFormat: @"/%d", statuses[i]]
	: @"/twice";
      expect = (3 == i) ? @"POST 'a=1' text/x-test" : @"GET '' -";
      request = [NSMutableURLRequest requestWithURL:
	[NSURL URLWithString: [base stringByAppendingString: path]]];
      [request setHTTPMethod: @"POST"];
      [request setHTTPBody:
	[@"a=1" dataUsingEncoding: NSASCIIStringEncoding]];
      [request setValue: @"text/x-test" forHTTPHeaderField: @"Content-Type"];

      PASS_EQUAL(fetchWithDelegate(request), expect,
	"delegate task, POST to %s", [path UTF8String])

#if __has_feature(blocks)
      PASS_EQUAL(fetchWithBlock(request), expect,
	"completion handler task, POST to %s", [path UTF8String])
#endif

      DESTROY(received);
      [NSURLConnection sendSynchronousRequest: request
			    returningResponse: &response
					error: NULL];
      PASS_EQUAL(received, expect,
	"NSURLConnection, POST to %s", [path UTF8String])
    }

  [server suspend];
  [server release];
  LEAVE_POOL
  return 0;
}

#else

int
main(void)
{
  START_SET("redirect method")
  SKIP("needs NSURLSession")
  END_SET("redirect method")
  return 0;
}

#endif
