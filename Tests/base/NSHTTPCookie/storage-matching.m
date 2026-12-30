#import <Foundation/Foundation.h>
#import "Testing.h"

#define NAME @"GSStorageMatching"

static void
clear(NSHTTPCookieStorage *storage)
{
  NSEnumerator	*e;
  NSHTTPCookie	*cookie;

  e = [[NSArray arrayWithArray: [storage cookies]] objectEnumerator];
  while ((cookie = [e nextObject]) != nil)
    {
      if ([[cookie name] hasPrefix: NAME])
	{
	  [storage deleteCookie: cookie];
	}
    }
}

static BOOL
has(NSHTTPCookieStorage *storage, NSString *url)
{
  NSEnumerator	*e;
  NSHTTPCookie	*cookie;

  e = [[storage cookiesForURL: [NSURL URLWithString: url]] objectEnumerator];
  while ((cookie = [e nextObject]) != nil)
    {
      if ([[cookie name] hasPrefix: NAME])
	{
	  return YES;
	}
    }
  return NO;
}

static void
store(NSHTTPCookieStorage *storage, NSString *attributes, NSString *from)
{
  NSURL		*url = [NSURL URLWithString: from];
  NSString	*header = [NAME stringByAppendingFormat: @"=1%@", attributes];
  NSDictionary	*fields;

  fields = [NSDictionary dictionaryWithObject: header forKey: @"Set-Cookie"];
  [storage setCookies:
    [NSHTTPCookie cookiesWithResponseHeaderFields: fields forURL: url]
	       forURL: url
      mainDocumentURL: nil];
}

/* Stores the cookie of a response from one URL and checks whether it is
 * returned for another one.
 */
static void
check(NSString *attributes, NSString *from, NSString *to, BOOL expected)
{
  NSHTTPCookieStorage	*storage;

  storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
  clear(storage);
  store(storage, attributes, from);
  PASS(has(storage, to) == expected, "cookie '%s' from %s is %sreturned for %s",
    [attributes UTF8String], [from UTF8String], expected ? "" : "not ",
    [to UTF8String]);
  clear(storage);
}

int
main()
{
  NSAutoreleasePool	*arp = [NSAutoreleasePool new];
  NSHTTPCookieStorage	*storage;
  NSString		*a = @"http://a.example.com/";

  START_SET("domain matching")
    check(@"", a, a, YES);
    check(@"", a, @"http://A.Example.COM/", YES);
    check(@"", a, @"http://sub.a.example.com/", NO);
    check(@"", a, @"http://aa.example.com/", NO);
    check(@"; Domain=example.com", a, @"http://b.example.com/", YES);
    check(@"; Domain=.example.com", a, @"http://example.com/", YES);
    check(@"; Domain=a.example.com", a, @"http://xa.example.com/", NO);
    check(@"; Domain=example.org", a, @"http://example.org/", NO);
    check(@"; Domain=com", a, @"http://example.com/", NO);
    check(@"; Domain=.com", a, a, NO);
    check(@"", @"http://localhost/", @"http://localhost/", YES);
    check(@"", @"http://127.0.0.1/", @"http://127.0.0.1/", YES);
    check(@"; Domain=0.0.1", @"http://127.0.0.1/", @"http://127.0.0.1/", NO);
  END_SET("domain matching")

  START_SET("secure and path")
    check(@"; Secure", @"https://a.example.com/",
      @"https://a.example.com/", YES);
    check(@"; Secure", @"https://a.example.com/", a, NO);
    check(@"; Path=/foo", a, @"http://a.example.com/foo", YES);
    check(@"; Path=/foo", a, @"http://a.example.com/foo/bar", YES);
    check(@"; Path=/foo", a, @"http://a.example.com/foobar", NO);
    check(@"; Path=/foo", a, a, NO);
    check(@"; Path=/foo/", a, @"http://a.example.com/foo/", YES);
    check(@"", @"http://a.example.com/x/y", @"http://a.example.com/x/z", YES);
    check(@"", @"http://a.example.com/x/y", a, NO);
  END_SET("secure and path")

  START_SET("maximum age")
    check(@"; Max-Age=100", a, a, YES);
    check(@"; Max-Age=0", a, a, NO);
    check(@"; Max-Age=-1", a, a, NO);

    storage = [NSHTTPCookieStorage sharedHTTPCookieStorage];
    clear(storage);
    store(storage, @"", a);
    store(storage, @"; Max-Age=0", a);
    PASS(!has(storage, a), "Max-Age=0 removes an existing cookie");

    clear(storage);
    store(storage, @"; Domain=example.com", a);
    store(storage, @"; Max-Age=0; Version=0", @"http://attacker.org/");
    PASS(has(storage, a), "another domain can't remove a cookie");
    clear(storage);
  END_SET("maximum age")

  [arp release];
  return 0;
}
