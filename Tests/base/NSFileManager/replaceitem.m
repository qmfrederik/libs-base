#import <Foundation/Foundation.h>
#import "Testing.h"

/* The documented values of the NSFileManagerItemReplacementOptions, and a
 * declaration of the method, so that this test also builds (and fails) with
 * a library which lacks them.
 */
#define	USE_NEW_METADATA	(1UL << 0)
#define	KEEP_BACKUP		(1UL << 1)

@interface NSFileManager (ReplaceItemTest)
- (BOOL) replaceItemAtURL: (NSURL*)originalItemURL
            withItemAtURL: (NSURL*)newItemURL
           backupItemName: (NSString*)backupItemName
                  options: (NSUInteger)options
         resultingItemURL: (NSURL**)resultingURL
                    error: (NSError**)error;
@end

static NSString	*root;

static NSString *
path(NSString *name)
{
  return [root stringByAppendingPathComponent: name];
}

static NSURL *
url(NSString *name)
{
  return [NSURL fileURLWithPath: path(name)];
}

static void
put(NSString *name, NSString *text)
{
  [text writeToFile: path(name)
	 atomically: NO
	   encoding: NSUTF8StringEncoding
	      error: NULL];
}

static NSString *
get(NSString *name)
{
  return [NSString stringWithContentsOfFile: path(name)
				   encoding: NSUTF8StringEncoding
				      error: NULL];
}

static BOOL
replace(NSString *original, NSString *replacement, NSString *backup,
  NSUInteger options, NSError **error)
{
  return [[NSFileManager defaultManager] replaceItemAtURL: url(original)
					    withItemAtURL: url(replacement)
					   backupItemName: backup
						  options: options
					 resultingItemURL: NULL
						    error: error];
}

static NSUInteger
permissions(NSString *name)
{
  return [[[NSFileManager defaultManager] attributesOfItemAtPath: path(name)
    error: NULL] filePosixPermissions];
}

int
main()
{
  START_SET("NSFileManager -replaceItemAtURL:...")

  NSFileManager	*mgr = [NSFileManager defaultManager];
  NSDictionary	*attr;
  NSURL		*result = nil;
  NSError	*error = nil;
  BOOL		ok;

  root = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  [mgr createDirectoryAtPath: root
    withIntermediateDirectories: YES
		     attributes: nil
			  error: NULL];

  put(@"original", @"old");
  put(@"replacement", @"new");
  ok = [mgr replaceItemAtURL: url(@"original")
	       withItemAtURL: url(@"replacement")
	      backupItemName: nil
		     options: 0
	    resultingItemURL: &result
		       error: &error];
  PASS(ok, "replaces a file")
  PASS_EQUAL(get(@"original"), @"new", "the original has the new content")
  PASS(NO == [mgr fileExistsAtPath: path(@"replacement")],
    "the replacement is gone")
  PASS_EQUAL([result path], path(@"original"), "returns the resulting URL")
  PASS([[mgr contentsOfDirectoryAtPath: root error: NULL] count] == 1,
    "leaves nothing else behind")

#if	!defined(_WIN32)
  attr = [NSDictionary dictionaryWithObject: [NSNumber numberWithInt: 0600]
				     forKey: NSFilePosixPermissions];
  [mgr setAttributes: attr ofItemAtPath: path(@"original") error: NULL];
  put(@"replacement", @"newer");
  replace(@"original", @"replacement", nil, 0, NULL);
  PASS(permissions(@"original") == 0600, "keeps the original permissions")

  put(@"replacement", @"newest");
  attr = [NSDictionary dictionaryWithObject: [NSNumber numberWithInt: 0640]
				     forKey: NSFilePosixPermissions];
  [mgr setAttributes: attr ofItemAtPath: path(@"replacement") error: NULL];
  replace(@"original", @"replacement", nil, USE_NEW_METADATA, NULL);
  PASS(permissions(@"original") == 0640,
    "NSFileManagerItemReplacementUsingNewMetadataOnly uses new permissions")
#endif

  put(@"original", @"old");
  put(@"replacement", @"new");
  put(@"backup", @"stale");
  ok = replace(@"original", @"replacement", @"backup", KEEP_BACKUP, &error);
  PASS(ok && [get(@"original") isEqual: @"new"]
    && [get(@"backup") isEqual: @"old"],
    "the backup can be kept, replacing an existing item")

  put(@"replacement", @"newer");
  ok = replace(@"original", @"replacement", @"backup", 0, &error);
  PASS(ok && [get(@"original") isEqual: @"newer"]
    && NO == [mgr fileExistsAtPath: path(@"backup")],
    "the backup is removed by default")

  put(@"original", @"old");
  error = nil;
  ok = replace(@"original", @"missing", nil, 0, &error);
  PASS(NO == ok && [[error domain] isEqual: NSCocoaErrorDomain]
    && [error code] == NSFileNoSuchFileError
    && [get(@"original") isEqual: @"old"],
    "a missing replacement is an error and keeps the original")

  put(@"replacement", @"new");
  error = nil;
  ok = replace(@"missing", @"replacement", nil, 0, &error);
  PASS(NO == ok && [error code] == NSFileNoSuchFileError
    && [get(@"replacement") isEqual: @"new"]
    && NO == [mgr fileExistsAtPath: path(@"missing")],
    "a missing original is an error")

  error = nil;
  ok = replace(@"original", @"replacement", @"replacement", 0, &error);
  PASS(NO == ok && error != nil && [get(@"original") isEqual: @"old"]
    && [get(@"replacement") isEqual: @"new"],
    "a backup name must not destroy the replacement")

  error = nil;
  ok = replace(@"original", @"replacement", @"a/b", 0, &error);
  PASS(NO == ok && [error code] == NSFileWriteInvalidFileNameError,
    "a backup name must not be a path")

  [mgr createDirectoryAtPath: path(@"dir")
    withIntermediateDirectories: NO
		     attributes: nil
			  error: NULL];
  [mgr createDirectoryAtPath: path(@"newdir")
    withIntermediateDirectories: NO
		     attributes: nil
			  error: NULL];
  put(@"dir/old", @"old");
  put(@"newdir/new", @"new");
  ok = replace(@"dir", @"newdir", nil, 0, &error);
  PASS(ok && [get(@"dir/new") isEqual: @"new"]
    && NO == [mgr fileExistsAtPath: path(@"dir/old")]
    && NO == [mgr fileExistsAtPath: path(@"newdir")],
    "replaces a directory")

  error = nil;
  ok = replace(@"dir/new", @"dir", nil, 0, &error);
  PASS(NO == ok && error != nil && [get(@"dir/new") isEqual: @"new"],
    "a failed replacement restores the original")

  [mgr removeItemAtPath: root error: NULL];

  END_SET("NSFileManager -replaceItemAtURL:...")

  return 0;
}
