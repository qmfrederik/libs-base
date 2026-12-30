/* A response body with a gzip or deflate Content-Encoding is decompressed. */
#import <Foundation/Foundation.h>
#import <GNUstepBase/NSData+GNUstepBase.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION && USE_ZLIB && __has_feature(blocks)

#import "Helpers/HTTPServer.h"
#import "NSRunLoop+TimeOutAdditions.h"

static NSData *
response(NSString *encoding, NSData *body)
{
  NSString	*head;
  NSMutableData	*d;

  head = [NSString stringWithFormat: @"HTTP/1.1 200 OK\r\n"
    @"Content-Encoding: %@\r\nContent-Length: %u\r\n\r\n",
    encoding, (unsigned)[body length]];
  d = [NSMutableData dataWithData:
    [head dataUsingEncoding: NSASCIIStringEncoding]];
  [d appendData: body];
  return d;
}

static NSData *
fetch(NSURL *url, NSError **error)
{
  __block BOOL		done = NO;
  __block NSData	*body = nil;
  __block NSError	*failure = nil;
  NSDate		*deadline;

  [[[NSURLSession sharedSession] dataTaskWithURL: url
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *e) {
      body = [data retain];
      failure = [e retain];
      done = YES;
    }] resume];
  deadline = [NSDate dateWithTimeIntervalSinceNow: 20];
  while (NO == done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
  *error = [failure autorelease];
  return [body autorelease];
}

int
main(void)
{
  ENTER_POOL
  NSBundle		*bundle;
  Class			routeClass;
  HTTPServer		*server;
  NSMutableArray	*routes;
  NSData		*hello;
  NSMutableData		*large;
  NSData		*got;
  NSError		*error;
  NSURLResponse		*reply;
  NSString		*base;
  struct {
    NSString	*path;
    NSString	*encoding;
    NSData	*body;
    NSData	*expect;
    const char	*what;
  } cases[6];
  static const uint8_t	zlibHello[]
    = { 0x78, 0xda, 0xcb, 0x48, 0xcd, 0xc9, 0xc9, 0x07, 0x00,
	0x06, 0x2c, 0x02, 0x15 };
  static const uint8_t	rawHello[]
    = { 0xcb, 0x48, 0xcd, 0xc9, 0xc9, 0x07, 0x00 };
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

  hello = [@"hello" dataUsingEncoding: NSASCIIStringEncoding];
  large = [NSMutableData dataWithLength: 200000];
  memset([large mutableBytes], 'a', [large length]);

  cases[0].path = @"/gzip";
  cases[0].encoding = @"gzip";
  cases[0].body = [hello gzipped: -1];
  cases[0].expect = hello;
  cases[0].what = "a gzip body";
  cases[1].path = @"/large";
  cases[1].encoding = @"x-gzip";
  cases[1].body = [large gzipped: -1];
  cases[1].expect = large;
  cases[1].what = "a gzip body which expands a lot";
  cases[2].path = @"/deflate";
  cases[2].encoding = @"deflate";
  cases[2].body = [NSData dataWithBytes: zlibHello length: sizeof(zlibHello)];
  cases[2].expect = hello;
  cases[2].what = "a deflate body";
  cases[3].path = @"/raw";
  cases[3].encoding = @"deflate";
  cases[3].body = [NSData dataWithBytes: rawHello length: sizeof(rawHello)];
  cases[3].expect = hello;
  cases[3].what = "a raw deflate body";
  cases[4].path = @"/unknown";
  cases[4].encoding = @"x-unknown";
  cases[4].body = hello;
  cases[4].expect = hello;
  cases[4].what = "a body with an unknown encoding";
  cases[5].path = @"/corrupt";
  cases[5].encoding = @"gzip";
  cases[5].body = hello;
  cases[5].expect = nil;
  cases[5].what = "a corrupt gzip body";

  routes = [NSMutableArray array];
  for (i = 0; i < 6; i++)
    {
      [routes addObject:
	[routeClass routeWithURL: [NSURL URLWithString: cases[i].path]
			  method: @"GET"
			response: response(cases[i].encoding, cases[i].body)]];
    }
  server = [[[bundle principalClass] alloc] initWithPort: 0 routes: routes];
  [server resume];
  base = [NSString stringWithFormat: @"http://127.0.0.1:%ld",
    (long)[server port]];

  for (i = 0; i < 6; i++)
    {
      NSURL	*url;

      url = [NSURL URLWithString:
	[base stringByAppendingString: cases[i].path]];
      error = nil;
      got = fetch(url, &error);
      if (cases[i].expect)
	{
	  PASS([got isEqual: cases[i].expect] && nil == error,
	    "NSURLSession loads %s", cases[i].what)
	}
      else
	{
	  PASS([error code] == NSURLErrorCannotDecodeContentData,
	    "NSURLSession fails for %s", cases[i].what)
	}

      error = nil;
      got = [NSURLConnection sendSynchronousRequest:
	[NSURLRequest requestWithURL: url
			 cachePolicy: NSURLRequestReloadIgnoringLocalCacheData
		     timeoutInterval: 20]
	returningResponse: &reply error: &error];
      if (cases[i].expect)
	{
	  PASS([got isEqual: cases[i].expect],
	    "NSURLConnection loads %s", cases[i].what)
	}
      else
	{
	  PASS([got length] == 0 && error != nil,
	    "NSURLConnection fails for %s", cases[i].what)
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
  START_SET("content encoding")
  SKIP("needs NSURLSession, zlib and blocks")
  END_SET("content encoding")
  return 0;
}

#endif
