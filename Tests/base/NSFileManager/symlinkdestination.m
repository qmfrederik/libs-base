#import <Foundation/Foundation.h>
#import "Testing.h"

int
main()
{
  START_SET("NSFileManager symbolic link destination")

#if	defined(_WIN32)
  SKIP("symbolic links are not supported")
#else
  NSFileManager	*mgr = [NSFileManager defaultManager];
  NSString	*root;
  NSString	*link;
  NSString	*file;
  NSString	*s;
  NSError	*error;

  root = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  link = [root stringByAppendingPathComponent: @"link"];
  file = [root stringByAppendingPathComponent: @"file"];
  [mgr createDirectoryAtPath: root
    withIntermediateDirectories: YES
		     attributes: nil
			  error: NULL];
  [mgr createFileAtPath: file contents: [NSData data] attributes: nil];
  [mgr createSymbolicLinkAtPath: link
	    withDestinationPath: @"missing-target"
			  error: NULL];

  error = nil;
  s = [mgr destinationOfSymbolicLinkAtPath: link error: &error];
  PASS_EQUAL(s, @"missing-target", "returns the target as stored in the link")

  error = nil;
  s = [mgr destinationOfSymbolicLinkAtPath: file error: &error];
  PASS(s == nil && [[error domain] isEqual: NSCocoaErrorDomain]
    && [error code] == NSFileReadUnknownError,
    "a file which is not a link gives an error")
  PASS_EQUAL([[error userInfo] objectForKey: NSFilePathErrorKey], file,
    "the error holds the path")
  PASS([[error userInfo] objectForKey: NSUnderlyingErrorKey] != nil,
    "the error holds the underlying error")

  error = nil;
  s = [mgr destinationOfSymbolicLinkAtPath:
    [root stringByAppendingPathComponent: @"missing"] error: &error];
  PASS(s == nil && [error code] == NSFileReadNoSuchFileError,
    "a missing link gives NSFileReadNoSuchFileError")

  s = [mgr destinationOfSymbolicLinkAtPath: file error: NULL];
  PASS(s == nil, "no error pointer is needed")

  [mgr removeItemAtPath: root error: NULL];
#endif

  END_SET("NSFileManager symbolic link destination")

  return 0;
}
