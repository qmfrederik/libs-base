#import "Testing.h"
#import "ObjectTesting.h"
#import <Foundation/Foundation.h>

#if	!defined(_WIN32)
#include <sys/stat.h>
#include <unistd.h>
#endif

int main()
{
  START_SET("NSData file/url loading")

  NSError	*error;
  NSString	*path;
  NSData	*data;

  // Try loading from a nonexistent path to trigger error
  path = @"/tmp/nonexistent_file.txt";
  data = [NSData dataWithContentsOfFile: path options: 0 error: &error];
  PASS(data == nil && error != nil,
    "+dataWithContentsOfFile:options:error: sets error on failure")

  data = [NSData dataWithContentsOfURL: [NSURL fileURLWithPath: path]
						       options: 0
							 error: &error];
  PASS(data == nil && error != nil,
    "+dataWithContentsOfURL:options:error: sets error on failure")

  // Try loading with bad path
  data = [NSData dataWithContentsOfFile: nil options: 0 error: &error];
  PASS(data == nil && error != nil,
    "+dataWithContentsOfURL:options:error: sets error when path is invalid")

  END_SET("NSData file/url loading")

  START_SET("NSData file/url writing")

  NSFileManager	*mgr = [NSFileManager defaultManager];
  NSString	*root;
  NSString	*directory;
  NSString	*missing;
  NSData	*data;
  unsigned	i;

  root = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  directory = [root stringByAppendingPathComponent: @"directory"];
  missing = [root stringByAppendingPathComponent: @"missing/file"];
  [mgr createDirectoryAtPath: directory
    withIntermediateDirectories: YES
		     attributes: nil
			  error: NULL];
  data = [@"data" dataUsingEncoding: NSUTF8StringEncoding];

  for (i = 0; i < 2; i++)
    {
      NSUInteger	options = (i == 0) ? 0 : NSDataWritingAtomic;
      NSError		*error = nil;
      BOOL		ok;

      ok = [data writeToFile: missing options: options error: &error];
      PASS(NO == ok
	&& [[error domain] isEqual: NSCocoaErrorDomain]
	&& [error code] == NSFileNoSuchFileError,
	"writing into a missing directory sets NSFileNoSuchFileError")
      PASS_EQUAL([[error userInfo] objectForKey: NSFilePathErrorKey], missing,
	"the write error holds the path")
      PASS([[error userInfo] objectForKey: NSUnderlyingErrorKey] != nil,
	"the write error holds the underlying error")

      error = nil;
      ok = [data writeToURL: [NSURL fileURLWithPath: missing]
		    options: options
		      error: &error];
      PASS(NO == ok && [error code] == NSFileNoSuchFileError,
	"-writeToURL:options:error: sets the error")

      error = nil;
      ok = [data writeToFile: directory options: options error: &error];
      PASS(NO == ok
	&& [[error domain] isEqual: NSCocoaErrorDomain]
	&& [error code] == NSFileWriteUnknownError,
	"writing onto a directory sets NSFileWriteUnknownError")

      PASS(NO == [data writeToFile: missing options: options error: NULL],
	"writing without an error pointer is allowed")

#if	!defined(_WIN32)
      if (geteuid() != 0)
	{
	  NSString	*path;

	  path = [directory stringByAppendingPathComponent: @"file"];
	  chmod([directory fileSystemRepresentation], 0500);
	  error = nil;
	  ok = [data writeToFile: path options: options error: &error];
	  chmod([directory fileSystemRepresentation], 0700);
	  PASS(NO == ok
	    && [[error domain] isEqual: NSCocoaErrorDomain]
	    && [error code] == NSFileWriteNoPermissionError,
	    "writing in a read-only directory sets NSFileWriteNoPermissionError")
	}
#endif
    }
  [mgr removeItemAtPath: root error: NULL];

  END_SET("NSData file/url writing")

  return 0;
}
