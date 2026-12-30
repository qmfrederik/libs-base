#import <Foundation/Foundation.h>
#import "Testing.h"

#define	PASS_MISSING(string, err, desc) \
  PASS((string) == nil && [[(err) domain] isEqual: NSCocoaErrorDomain] \
    && [(err) code] == NSFileReadNoSuchFileError, desc)

int
main()
{
  START_SET("NSString reading errors")

  NSString		*path;
  NSURL			*url;
  NSString		*s;
  NSError		*error;
  NSStringEncoding	enc;

  path = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  url = [NSURL fileURLWithPath: path];

  error = nil;
  s = [NSString stringWithContentsOfFile: path
				encoding: NSUTF8StringEncoding
				   error: &error];
  PASS_MISSING(s, error,
    "+stringWithContentsOfFile:encoding:error: sets the error")

  error = nil;
  s = [NSString stringWithContentsOfFile: path
			    usedEncoding: &enc
				   error: &error];
  PASS_MISSING(s, error,
    "+stringWithContentsOfFile:usedEncoding:error: sets the error")

  error = nil;
  s = [NSString stringWithContentsOfURL: url
			       encoding: NSUTF8StringEncoding
				  error: &error];
  PASS_MISSING(s, error,
    "+stringWithContentsOfURL:encoding:error: sets the error")

  error = nil;
  s = [NSString stringWithContentsOfURL: url
			   usedEncoding: &enc
				  error: &error];
  PASS_MISSING(s, error,
    "+stringWithContentsOfURL:usedEncoding:error: sets the error")

  s = [NSString stringWithContentsOfFile: path
				encoding: NSUTF8StringEncoding
				   error: NULL];
  PASS(s == nil, "reading without an error pointer is allowed")

  END_SET("NSString reading errors")

  return 0;
}
