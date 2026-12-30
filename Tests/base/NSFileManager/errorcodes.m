#import <Foundation/Foundation.h>
#import "Testing.h"

#if	!defined(_WIN32)
#include <sys/stat.h>
#include <unistd.h>
#endif

#define	PASS_ERROR(failed, err, expected, desc) \
  PASS((failed) && [[(err) domain] isEqual: NSCocoaErrorDomain] \
    && [(err) code] == (expected), desc)

int
main()
{
  START_SET("NSFileManager error codes")

  NSFileManager	*mgr = [NSFileManager defaultManager];
  NSString	*root;
  NSString	*missing;
  NSString	*target;
  NSString	*file;
  NSDictionary	*attr;
  NSError	*error;
  BOOL		failed;

  root = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  missing = [root stringByAppendingPathComponent: @"missing"];
  target = [root stringByAppendingPathComponent: @"target"];
  file = [root stringByAppendingPathComponent: @"file"];
  [mgr createDirectoryAtPath: root
    withIntermediateDirectories: YES
		     attributes: nil
			  error: NULL];
  [mgr createFileAtPath: file contents: [NSData data] attributes: nil];

  error = nil;
  failed = ![mgr removeItemAtPath: missing error: &error];
  PASS_ERROR(failed, error, NSFileNoSuchFileError,
    "removing a missing file")
  PASS_EQUAL([[error userInfo] objectForKey: NSFilePathErrorKey], missing,
    "the error holds the path")
  PASS([[error userInfo] objectForKey: NSUnderlyingErrorKey] != nil,
    "the error holds the underlying error")

  error = nil;
  failed = [mgr contentsOfDirectoryAtPath: missing error: &error] == nil;
  PASS_ERROR(failed, error, NSFileReadNoSuchFileError,
    "listing a missing directory")

  error = nil;
  failed = [mgr contentsOfDirectoryAtPath: file error: &error] == nil;
  PASS_ERROR(failed, error, NSFileReadUnknownError,
    "listing a file which is not a directory")

  error = nil;
  failed = ![mgr moveItemAtPath: missing toPath: target error: &error];
  PASS_ERROR(failed, error, NSFileNoSuchFileError,
    "moving a missing file")

  error = nil;
  failed = ![mgr moveItemAtPath: file toPath: root error: &error];
  PASS_ERROR(failed, error, NSFileWriteFileExistsError,
    "moving onto an existing item")

  error = nil;
  failed = ![mgr copyItemAtPath: missing toPath: target error: &error];
  PASS_ERROR(failed, error, NSFileReadNoSuchFileError,
    "copying a missing file")

  error = nil;
  failed = [mgr attributesOfItemAtPath: missing error: &error] == nil;
  PASS_ERROR(failed, error, NSFileReadNoSuchFileError,
    "attributes of a missing file")

  error = nil;
  failed = [mgr attributesOfFileSystemForPath: missing error: &error] == nil;
  PASS_ERROR(failed, error, NSFileReadNoSuchFileError,
    "file system attributes of a missing file")

  attr = [NSDictionary dictionaryWithObject: [NSNumber numberWithInt: 0600]
				     forKey: NSFilePosixPermissions];
  error = nil;
  failed = ![mgr setAttributes: attr ofItemAtPath: missing error: &error];
  PASS_ERROR(failed, error, NSFileNoSuchFileError,
    "setting attributes of a missing file")

  error = nil;
  failed = ![mgr createDirectoryAtPath: root
	   withIntermediateDirectories: NO
			    attributes: nil
				 error: &error];
  PASS_ERROR(failed, error, NSFileWriteFileExistsError,
    "creating an existing directory")

  error = nil;
  failed = ![mgr createDirectoryAtPath:
    [missing stringByAppendingPathComponent: @"sub"]
	   withIntermediateDirectories: NO
			    attributes: nil
				 error: &error];
  PASS_ERROR(failed, error, NSFileNoSuchFileError,
    "creating a directory in a missing directory")

#if	!defined(_WIN32)
  error = nil;
  failed = ![mgr createSymbolicLinkAtPath: file
		      withDestinationPath: missing
				    error: &error];
  PASS_ERROR(failed, error, NSFileWriteFileExistsError,
    "creating a link where a file exists")

  if (geteuid() != 0)
    {
      chmod([file fileSystemRepresentation], 0);
      error = nil;
      failed = ![mgr copyItemAtPath: file toPath: target error: &error];
      PASS_ERROR(failed, error, NSFileReadNoPermissionError,
	"copying an unreadable file")

      chmod([root fileSystemRepresentation], 0500);
      error = nil;
      failed = ![mgr removeItemAtPath: file error: &error];
      PASS_ERROR(failed, error, NSFileWriteNoPermissionError,
	"removing from a read-only directory")

      error = nil;
      failed = ![mgr createDirectoryAtPath: target
	       withIntermediateDirectories: NO
				attributes: nil
				     error: &error];
      PASS_ERROR(failed, error, NSFileWriteNoPermissionError,
	"creating a directory in a read-only directory")
      chmod([root fileSystemRepresentation], 0700);
    }
#endif

  [mgr removeItemAtPath: root error: NULL];

  END_SET("NSFileManager error codes")

  return 0;
}
