/*
 * openstep-depth.m - regression test for the recursion depth of the
 * OpenStep property list parser.  Very deeply nested input used to
 * exhaust the stack and crash the process.
 */

#import <Foundation/Foundation.h>
#import "ObjectTesting.h"

static id
parse(NSString *unit, NSUInteger count, NSString *end, NSError **error)
{
  NSMutableString	*s = [NSMutableString string];
  NSUInteger		i;

  for (i = 0; i < count; i++)
    {
      [s appendString: unit];
    }
  for (i = 0; i < count; i++)
    {
      [s appendString: end];
    }
  *error = nil;
  return [NSPropertyListSerialization
    propertyListWithData: [s dataUsingEncoding: NSUTF8StringEncoding]
		 options: NSPropertyListImmutable
		  format: NULL
		   error: error];
}

int
main(int argc, char *argv[])
{
  START_SET("NSPropertyList OpenStep nesting depth")
  NSError	*error;

  PASS(parse(@"(", 512, @")", &error) != nil, "512 nested arrays parse")
  PASS(parse(@"(", 513, @")", &error) == nil && error != nil,
    "513 nested arrays are rejected")
  PASS(parse(@"(", 200000, @"", &error) == nil && error != nil,
    "unterminated deeply nested arrays give an error")
  PASS(parse(@"{a=", 200000, @"", &error) == nil && error != nil,
    "unterminated deeply nested dictionaries give an error")

  END_SET("NSPropertyList OpenStep nesting depth")

  return 0;
}
