#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"

/* Changing case can change the number of characters. */

static NSString *
str(const char *utf8)
{
  return [NSString stringWithUTF8String: utf8];
}

int main()
{
  START_SET("NSString case mapping")

#if	!defined(GS_USE_ICU) || !GS_USE_ICU
  SKIP("The ICU library was not available when GNUstep-base was built")
#endif

  NSString	*sharp = str("stra\xc3\x9f" "e");
  NSString	*wide = str("stra\xc3\x9f" "e \xef\xac\x81");

  PASS_EQUAL([sharp uppercaseString], @"STRASSE",
    "-uppercaseString expands a sharp s in a Latin-1 string")
  PASS_EQUAL([wide uppercaseString], @"STRASSE FI",
    "-uppercaseString expands a sharp s and a ligature")
  PASS_EQUAL([[NSMutableString stringWithString: wide] uppercaseString],
    @"STRASSE FI", "-uppercaseString expands in a mutable string")
  PASS_EQUAL([str("\xc4\xb0") lowercaseString], str("i\xcc\x87"),
    "-lowercaseString of a dotted capital I keeps the dot")
  PASS_EQUAL([[NSMutableString stringWithString: str("\xc4\xb0X")]
    lowercaseString], str("i\xcc\x87x"),
    "-lowercaseString expands in a mutable string")
  PASS_EQUAL([str("\xf0\x90\x90\x80") lowercaseString],
    str("\xf0\x90\x90\xa8"),
    "-lowercaseString converts characters outside the BMP")
  PASS_EQUAL([str("abc \xc3\xa9 123") uppercaseString],
    str("ABC \xc3\x89 123"), "-uppercaseString of simple characters")
  PASS_EQUAL([str("ABC \xc3\x89 123") lowercaseString],
    str("abc \xc3\xa9 123"), "-lowercaseString of simple characters")
  PASS_EQUAL([@"" uppercaseString], @"", "-uppercaseString of empty string")

  END_SET("NSString case mapping")
  return 0;
}
