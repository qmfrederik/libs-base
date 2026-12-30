/* NSURLSession loads data: URLs. */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if GS_HAVE_NSURLSESSION && __has_feature(blocks)

#import "NSRunLoop+TimeOutAdditions.h"

@interface Delegate : NSObject
{
@public
  NSURLSessionResponseDisposition	disposition;
  NSMutableData				*body;
  NSString				*type;
  NSError				*error;
  BOOL					done;
}
@end

@implementation Delegate
- (id) init
{
  if ((self = [super init]) != nil)
    {
      body = [NSMutableData new];
      disposition = NSURLSessionResponseAllow;
    }
  return self;
}
- (void) dealloc
{
  [body release];
  [type release];
  [error release];
  [super dealloc];
}
- (void) URLSession: (NSURLSession *)session
	   dataTask: (NSURLSessionDataTask *)task
 didReceiveResponse: (NSURLResponse *)response
{
  type = [[response MIMEType] copy];
  [task resumeWithResponseDisposition: disposition];
}
- (void) URLSession: (NSURLSession *)session
	   dataTask: (NSURLSessionDataTask *)task
     didReceiveData: (NSData *)data
{
  [body appendData: data];
}
- (void) URLSession: (NSURLSession *)session
	       task: (NSURLSessionTask *)task
didCompleteWithError: (NSError *)e
{
  error = [e retain];
  done = YES;
}
@end

static void
waitFor(volatile BOOL *done)
{
  NSDate	*deadline = [NSDate dateWithTimeIntervalSinceNow: 10];

  while (NO == *done && [[NSRunLoop currentRunLoop] runSliceUntil: deadline])
    ;
}

static NSData *
load(NSString *url, NSURLResponse **response, NSError **error)
{
  __block BOOL			done = NO;
  __block NSData		*body = nil;
  __block NSURLResponse		*reply = nil;
  __block NSError		*failure = nil;

  [[[NSURLSession sharedSession] dataTaskWithURL: [NSURL URLWithString: url]
    completionHandler: ^(NSData *data, NSURLResponse *r, NSError *e) {
      body = [data retain];
      reply = [r retain];
      failure = [e retain];
      done = YES;
    }] resume];
  waitFor(&done);
  *response = [reply autorelease];
  *error = [failure autorelease];
  return [body autorelease];
}

static Delegate *
loadWithDelegate(NSString *url, NSURLSessionResponseDisposition disposition)
{
  Delegate	*delegate = AUTORELEASE([Delegate new]);
  NSURLSession	*session;

  delegate->disposition = disposition;
  session = [NSURLSession sessionWithConfiguration:
    [NSURLSessionConfiguration defaultSessionConfiguration]
    delegate: (id<NSURLSessionDelegate>)delegate
    delegateQueue: nil];
  [[session dataTaskWithURL: [NSURL URLWithString: url]] resume];
  waitFor(&delegate->done);
  [session finishTasksAndInvalidate];
  return delegate;
}

int
main(void)
{
  ENTER_POOL
  NSData		*hi;
  NSData		*got;
  NSURLResponse		*response;
  NSError		*error;
  Delegate		*delegate;
  __block BOOL		done = NO;
  __block NSData	*file = nil;

  hi = [@"hi" dataUsingEncoding: NSASCIIStringEncoding];

  got = load(@"data:text/html;base64,aGk=", &response, &error);
  PASS([got isEqual: hi] && nil == error, "loads a base64 data URL")
  PASS_EQUAL([response MIMEType], @"text/html",
    "the response has the MIME type of the URL")
  PASS([response expectedContentLength] == 2,
    "the response has the length of the data")

  got = load(@"data:,h%69", &response, &error);
  PASS([got isEqual: hi] && nil == error,
    "loads a percent encoded data URL")

  got = load(@"data:text/plain", &response, &error);
  PASS(nil == got && [[error domain] isEqualToString: NSURLErrorDomain],
    "a data URL without a comma fails")

  delegate = loadWithDelegate(@"data:text/plain,hi", NSURLSessionResponseAllow);
  PASS([delegate->body isEqual: hi] && nil == delegate->error
    && [delegate->type isEqualToString: @"text/plain"],
    "a delegate receives the response and data")

  delegate = loadWithDelegate(@"data:text/plain,hi",
    NSURLSessionResponseCancel);
  PASS(delegate->done && [delegate->body length] == 0
    && [delegate->error code] == NSURLErrorCancelled,
    "a delegate may cancel after the response")

  [[[NSURLSession sharedSession]
    downloadTaskWithURL: [NSURL URLWithString: @"data:,hi"]
    completionHandler: ^(NSURL *location, NSURLResponse *r, NSError *e) {
      file = [[NSData alloc] initWithContentsOfURL: location];
      done = YES;
    }] resume];
  waitFor(&done);
  PASS_EQUAL(file, hi, "downloads a data URL")
  [file release];

  LEAVE_POOL
  return 0;
}

#else

int
main(void)
{
  START_SET("data URL")
  SKIP("needs NSURLSession and blocks")
  END_SET("data URL")
  return 0;
}

#endif
