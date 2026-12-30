#import "ObjectTesting.h"
#import <Foundation/Foundation.h>
#import "GNUstepBase/GSConfig.h"

#define MARKER @"file-content-marker"

/* Returns the XML of the document parsed from the string.
 */
static NSString *
parsed(NSString *xml, NSUInteger options)
{
  NSXMLDocument	*document;
  NSString	*result;

  document = [[NSXMLDocument alloc]
    initWithData: [xml dataUsingEncoding: NSUTF8StringEncoding]
	 options: options
	   error: NULL];
  result = [document XMLString];
  RELEASE(document);
  return result;
}

static BOOL
contains(NSString *string, NSString *part)
{
  return [string rangeOfString: part].length > 0;
}

int
main()
{
  START_SET("NSXMLDocument external entities")
#if !GS_USE_LIBXML
    SKIP("library built without libxml2")
#else
  NSString	*path;
  NSString	*declaration;
  NSString	*url;
  NSString	*general;
  NSString	*parameter;
  NSString	*result;
  NSUInteger	never = NSXMLNodeLoadExternalEntitiesNever;

  path = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [[NSProcessInfo processInfo] globallyUniqueString]];
  [MARKER writeToFile: path
	   atomically: NO
	     encoding: NSUTF8StringEncoding
		error: NULL];
  url = [[NSURL fileURLWithPath: path] absoluteString];
  general = [NSString stringWithFormat:
    @"<!DOCTYPE r [<!ENTITY e SYSTEM \"%@\">]><r>&e;</r>", url];

  result = parsed(general, never);
  PASS(result != nil && !contains(result, MARKER),
    "Never does not read a file named by an external entity");

  result = parsed([NSString stringWithFormat:
    @"<!DOCTYPE r [<!ENTITY e SYSTEM \"%@\">"
    @"<!ENTITY i \"&e;\">]><r>&i;</r>", url], never);
  PASS(!contains(result, MARKER),
    "Never does not read a file through an internal entity");

  /* A parameter entity whose text declares an entity.
   */
  declaration = [path stringByAppendingString: @".dtd"];
  [@"<!ENTITY x \"file-content-marker\">" writeToFile: declaration
					   atomically: NO
					     encoding: NSUTF8StringEncoding
						error: NULL];
  parameter = [NSString stringWithFormat:
    @"<!DOCTYPE r [<!ENTITY %% p SYSTEM \"%@\"> %%p;]><r>&x;</r>",
    [[NSURL fileURLWithPath: declaration] absoluteString]];
  result = parsed(parameter, never);
  PASS(!contains(result, MARKER),
    "Never does not read a file named by a parameter entity");

  result = parsed([NSString stringWithFormat:
    @"<!DOCTYPE r [<!ENTITY %% p '<!ENTITY y SYSTEM \"%@\">'> %%p;]>"
    @"<r>&y;</r>", url], never);
  PASS(!contains(result, MARKER),
    "Never does not read a file declared by an internal parameter entity");

  result = parsed(@"<!DOCTYPE r [<!ENTITY i \"value\">]><r a=\"&i;\">&i;</r>",
    never);
  PASS(contains(result, @"<r a=\"value\">value</r>"),
    "Never still substitutes internal entities");

  result = parsed(@"<r>a &amp; b &#65;</r>", never);
  PASS(contains(result, @"<r>a &amp; b A</r>"),
    "Never parses predefined and character references");

  [[NSFileManager defaultManager] removeItemAtPath: path error: NULL];
  [[NSFileManager defaultManager] removeItemAtPath: declaration error: NULL];
#endif
  END_SET("NSXMLDocument external entities")
  return 0;
}
