/* The values of a repeated response header are joined with a comma, and each
 * repeated Set-Cookie header still sets its cookie.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION && __has_feature(blocks)

#import "Helpers/HTTPServer.h"
#import "NSRunLoop+TimeOutAdditions.h"

static NSString *
cookieValue(NSHTTPCookieStorage *storage, NSString *name)
{
  NSEnumerator	*e = [[storage cookies] objectEnumerator];
  NSHTTPCookie	*cookie;

  while ((cookie = [e nextObject]) != nil)
    {
      if ([[cookie name] isEqualToString: name])
	{
	  return [cookie value];
	}
    }
  return nil;
}

int
main(void)
{
  ENTER_POOL
  NSBundle			*bundle;
  Class				routeClass;
  HTTPServer			*server;
  NSURLSessionConfiguration	*configuration;
  NSURLSession			*session;
  NSHTTPCookieStorage		*storage;
  NSEnumerator			*e;
  NSHTTPCookie			*cookie;
  NSURL				*url;
  NSDate			*deadline;
  __block BOOL			done = NO;
  __block NSHTTPURLResponse	*response = nil;
  static const char		*reply
    = "HTTP/1.1 200 OK\r\n"
    "X-Repeated: 1\r\n"
    "x-repeated: 2\r\n"
    "X-Repeated: 3\r\n"
    "X-Single: a, b\r\n"
    "Set-Cookie: gsfirst=1; Expires=Wed, 09 Jun 2100 10:18:14 GMT; Path=/\r\n"
    "Set-Cookie: gssame=old; Path=/\r\n"
    "Set-Cookie: gssecond=2; Path=/\r\n"
    "Set-Cookie: gssame=new; Path=/\r\n"
    "Content-Length: 0\r\n\r\n";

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
    [NSArray arrayWithObject:
      [routeClass routeWithURL: [NSURL URLWithString: @"/repeated"]
			method: @"GET"
		      response: [NSData dataWithBytes: reply
					       length: strlen(reply)]]]];
  [server resume];
  url = [NSURL URLWithString: [NSString stringWithFormat:
    @"http://127.0.0.1:%ld/repeated", (long)[server port]]];

  storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
  configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
  [configuration setHTTPCookieStorage: storage];
  [configuration setHTTPCookieAcceptPolicy: NSHTTPCookieAcceptPolicyAlways];
  [configuration setHTTPShouldSetCookies: YES];
  session = [NSURLSession sessionWithConfiguration: configuration];

  [[session dataTaskWithURL: url
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *error) {
      response = (NSHTTPURLResponse *)[r retain];
      done = YES;
    }] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 20];
  while (NO == done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;

  PASS_EQUAL([[response allHeaderFields] objectForKey: @"X-Repeated"],
    @"1, 2, 3", "the values of a repeated header are joined")
  PASS_EQUAL([[response allHeaderFields] objectForKey: @"X-Single"],
    @"a, b", "a header which is not repeated is unchanged")
  PASS_EQUAL(cookieValue(storage, @"gsfirst"), @"1",
    "the cookie of the first Set-Cookie header is set")
  PASS_EQUAL(cookieValue(storage, @"gssecond"), @"2",
    "the cookie of a later Set-Cookie header is set")
  PASS_EQUAL(cookieValue(storage, @"gssame"), @"new",
    "the last Set-Cookie header for a name wins")

  e = [[NSArray arrayWithArray: [storage cookies]] objectEnumerator];
  while ((cookie = [e nextObject]) != nil)
    {
      if ([[cookie name] hasPrefix: @"gs"])
	{
	  [storage deleteCookie: cookie];
	}
    }
  [response release];
  [session finishTasksAndInvalidate];
  [server suspend];
  [server release];
  LEAVE_POOL
  return 0;
}

#else

int
main(void)
{
  START_SET("repeated header")
  SKIP("needs NSURLSession and blocks")
  END_SET("repeated header")
  return 0;
}

#endif
