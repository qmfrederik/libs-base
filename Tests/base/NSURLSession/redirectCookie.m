/* A cookie set by a redirect response is sent with the redirected request. */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION

#import "Helpers/HTTPServer.h"
#import "NSRunLoop+TimeOutAdditions.h"

/* Answers with the cookies it was sent. */
@interface CookieEcho : NSObject
- (NSData *)responseForRequest: (NSURLRequest *)request;
@end

@implementation CookieEcho
- (NSData *)responseForRequest: (NSURLRequest *)request
{
  NSString	*cookie = [request valueForHTTPHeaderField: @"Cookie"];
  NSString	*s;

  if (nil == cookie)
    {
      cookie = @"none";
    }
  s = [NSString stringWithFormat:
    @"HTTP/1.1 200 OK\r\nContent-Length: %u\r\n\r\n%@",
    (unsigned)[cookie length], cookie];
  return [s dataUsingEncoding: NSASCIIStringEncoding];
}
@end

/* Follows each redirect and collects the body. */
@interface Delegate : NSObject
{
@public
  NSMutableData	*body;
  BOOL		done;
}
@end

@implementation Delegate
- (id) init
{
  if ((self = [super init]) != nil)
    {
      body = [NSMutableData new];
    }
  return self;
}
- (void) dealloc
{
  [body release];
  [super dealloc];
}
- (void) URLSession: (NSURLSession *)session
	   dataTask: (NSURLSessionDataTask *)task
     didReceiveData: (NSData *)data
{
  [body appendData: data];
}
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
fetch(NSURLRequest *request)
{
  Delegate	*delegate = AUTORELEASE([Delegate new]);
  NSURLSession	*session;
  NSDate	*deadline;
  NSString	*result;

  session = [NSURLSession sessionWithConfiguration:
    [NSURLSessionConfiguration defaultSessionConfiguration]
    delegate: (id<NSURLSessionDelegate>)delegate
    delegateQueue: nil];
  [[session dataTaskWithRequest: request] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 20];
  while (NO == delegate->done
    && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  [session finishTasksAndInvalidate];
  result = [[NSString alloc] initWithData: delegate->body
				 encoding: NSASCIIStringEncoding];
  return AUTORELEASE(result);
}

#if __has_feature(blocks)
static NSString *
fetchWithBlock(NSURLRequest *request)
{
  __block BOOL		done = NO;
  __block NSData	*body = nil;
  NSDate		*deadline;
  NSString		*result;

  [[[NSURLSession sharedSession] dataTaskWithRequest: request
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *e) {
      body = [data retain];
      done = YES;
    }] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 20];
  while (NO == done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  result = [[NSString alloc] initWithData: body
				 encoding: NSASCIIStringEncoding];
  [body release];
  return AUTORELEASE(result);
}
#endif

static NSData *
redirect(NSString *location, NSString *cookie)
{
  NSString	*s;

  s = [NSString stringWithFormat: @"HTTP/1.1 302 Found\r\n"
    @"Set-Cookie: %@; Path=/\r\nLocation: %@\r\nContent-Length: 0\r\n\r\n",
    cookie, location];
  return [s dataUsingEncoding: NSASCIIStringEncoding];
}

int
main(void)
{
  ENTER_POOL
  NSHTTPCookieStorage	*storage;
  NSHTTPCookie		*other;
  NSBundle		*bundle;
  Class			routeClass;
  HTTPServer		*server;
  NSArray		*routes;
  NSString		*base;
  NSString		*elsewhere;
  NSMutableURLRequest	*request;
  NSURLRequest		*sameHost;
  NSURLRequest		*crossHost;
  NSString		*got;
  NSEnumerator		*e;
  NSHTTPCookie		*cookie;

  bundle = [NSBundle bundleWithPath: [[[NSFileManager defaultManager]
    currentDirectoryPath]
    stringByAppendingPathComponent: @"Helpers/HTTPServer.bundle"]];
  if (NO == [bundle load])
    {
      [NSException raise: NSInternalInconsistencyException
		  format: @"failed to load HTTPServer.bundle"];
    }
  routeClass = [bundle classNamed: @"Route"];
  server = [[[bundle principalClass] alloc] initWithPort: 0 routes: nil];
  base = [NSString stringWithFormat: @"http://127.0.0.1:%ld",
    (long)[server port]];
  elsewhere = [NSString stringWithFormat: @"http://localhost:%ld",
    (long)[server port]];
  routes = [NSArray arrayWithObjects:
    [routeClass routeWithURL: [NSURL URLWithString: @"/set"]
		      method: @"GET"
		    response: redirect(@"/echo", @"gsredirect=1")],
    [routeClass routeWithURL: [NSURL URLWithString: @"/cross"]
		      method: @"GET"
		    response: redirect(
      [elsewhere stringByAppendingString: @"/echo"], @"gsredirect=1")],
    [routeClass routeWithURL: [NSURL URLWithString: @"/echo"]
		      method: @"GET"
		      target: AUTORELEASE([CookieEcho new])
		    selector: @selector(responseForRequest:)],
    nil];
  [server setRoutes: routes];
  [server resume];

  storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
  other = [NSHTTPCookie cookieWithProperties:
    [NSDictionary dictionaryWithObjectsAndKeys:
      @"gsother", NSHTTPCookieName, @"2", NSHTTPCookieValue,
      @"localhost", NSHTTPCookieDomain, @"/", NSHTTPCookiePath, nil]];

  sameHost = [NSURLRequest requestWithURL:
    [NSURL URLWithString: [base stringByAppendingString: @"/set"]]];
  crossHost = [NSURLRequest requestWithURL:
    [NSURL URLWithString: [base stringByAppendingString: @"/cross"]]];

  got = fetch(sameHost);
  PASS([got rangeOfString: @"gsredirect=1"].length > 0,
    "a delegate task sends the cookie set by a redirect")

  [storage setCookie: other];
  got = fetch(crossHost);
  PASS([got rangeOfString: @"gsother=2"].length > 0
    && [got rangeOfString: @"gsredirect"].length == 0,
    "a delegate task sends the cookies of the host redirected to")

#if __has_feature(blocks)
  got = fetchWithBlock(sameHost);
  PASS([got rangeOfString: @"gsredirect=1"].length > 0,
    "a completion handler task sends the cookie set by a redirect")

  got = fetchWithBlock(crossHost);
  PASS([got rangeOfString: @"gsother=2"].length > 0
    && [got rangeOfString: @"gsredirect"].length == 0,
    "a completion handler task sends the cookies of the host redirected to")

  request = [NSMutableURLRequest requestWithURL: [sameHost URL]];
  [request setHTTPShouldHandleCookies: NO];
  got = fetchWithBlock(request);
  PASS_EQUAL(got, @"none",
    "no cookies are sent for a request which does not handle them")
#endif

  e = [[NSArray arrayWithArray: [storage cookies]] objectEnumerator];
  while ((cookie = [e nextObject]) != nil)
    {
      if ([[cookie name] isEqualToString: @"gsredirect"]
	|| [[cookie name] isEqualToString: @"gsother"])
	{
	  [storage deleteCookie: cookie];
	}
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
  START_SET("redirect cookies")
  SKIP("needs NSURLSession")
  END_SET("redirect cookies")
  return 0;
}

#endif
