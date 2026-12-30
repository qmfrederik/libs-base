#import <Foundation/Foundation.h>
#import "Testing.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

/* -scanDouble: rounds like strtod, and integer digits beyond its precision
   still count towards the magnitude. */

static BOOL
matchesStrtod(const char *text)
{
  NSString	*s = [NSString stringWithUTF8String: text];
  NSScanner	*sc = [NSScanner scannerWithString: s];
  double	scanned = 0.0;
  double	expected = strtod(text, NULL);

  if (NO == [sc scanDouble: &scanned])
    {
      return NO;
    }
  if (fabs(scanned - expected) > fabs(expected) * 1e-15)
    {
      return NO;
    }
  return [sc isAtEnd];
}

static BOOL
matchesExactly(const char *text)
{
  NSString	*s = [NSString stringWithUTF8String: text];
  NSScanner	*sc = [NSScanner scannerWithString: s];
  double	scanned = 0.0;
  double	expected = strtod(text, NULL);

  return [sc scanDouble: &scanned] && [sc isAtEnd]
    && memcmp(&scanned, &expected, sizeof(double)) == 0;
}

int main(void)
{
  START_SET("NSScanner scanDouble: rounding")
  /* 2^53 + 1 lies exactly half way between two doubles, so a non-zero digit
   * far to the right must make it round up.
   */
  NSMutableString	*half;
  NSScanner		*sc;
  double		d = 0.0;
  double		e = 0.0;
  int			i;

  PASS(matchesExactly("2.2250738585072014e-308"), "smallest normal double")
  PASS(matchesExactly("4.9406564584124654e-324"), "smallest denormal")
  PASS(matchesExactly("1.715373926431966e+178"), "large exponent")
  PASS(matchesExactly("1.0715660391465826e-75"), "small exponent")
  PASS(matchesExactly("-1.3475090132806154e-197"), "negative value")
  PASS(matchesExactly("9007199254740993"), "half way rounds to even")
  PASS(matchesExactly("9007199254740993.00000000000000000001"),
    "digit after half way rounds up")

  half = [NSMutableString stringWithString: @"9007199254740993."];
  for (i = 0; i < 1000; i++)
    {
      [half appendString: @"0"];
    }
  [half appendString: @"1"];
  sc = [NSScanner scannerWithString: half];
  PASS([sc scanDouble: &d] && [sc isAtEnd] && d == 9007199254740994.0,
    "a digit far after half way still rounds up")

  sc = [NSScanner scannerWithString: @"1e99999999999 -1e-99999999999"];
  PASS([sc scanDouble: &d] && [sc scanDouble: &e] && [sc isAtEnd]
    && d == HUGE_VAL && e == 0.0,
    "out of range values give HUGE_VAL and zero")

  sc = [NSScanner scannerWithString: @"3,5"];
  [sc setLocale: (id)[[[NSLocale alloc]
    initWithLocaleIdentifier: @"de_DE"] autorelease]];
  PASS([sc scanDouble: &d] && d == 3.5,
    "scanDouble: uses the decimal separator of an NSLocale")

  [sc setScanLocation: 0];
  {
    NSDecimal	dec;

    PASS([sc scanDecimal: &dec] && [sc isAtEnd]
      && [[NSDecimalNumber decimalNumberWithDecimal: dec] doubleValue] == 3.5,
      "scanDecimal: uses the decimal separator of an NSLocale")
  }
  END_SET("NSScanner scanDouble: rounding")

  START_SET("NSScanner scanDouble: long mantissas")
  NSScanner		*sc;
  double		d = 0.0;

  PASS(matchesStrtod("999999999999999999"),
    "18 integer digits, nothing ignored")
  PASS(matchesStrtod("1234567890123456789"),
    "19 integer digits")
  PASS(matchesStrtod("18446744073709551616"),
    "20 integer digits")
  PASS(matchesStrtod("123456789012345678901"),
    "21 integer digits")
  PASS(matchesStrtod("1000000000000000000000"),
    "22 integer digits, ignored digits all zero")
  PASS(matchesStrtod("-18446744073709551616"),
    "a negative value keeps its magnitude")
  PASS(matchesStrtod("00018446744073709551616"),
    "leading zeros do not count as digits")
  PASS(matchesStrtod("18446744073709551616.5"),
    "ignored integer digits before a decimal point")
  PASS(matchesStrtod("1234567890123456789012.5"),
    "several ignored integer digits before a decimal point")
  PASS(matchesStrtod("123456789012345678.5"),
    "18 integer digits and a fraction")
  PASS(matchesStrtod("0.12345678901234567890123"),
    "ignored digits in the fraction do not change the magnitude")
  PASS(matchesStrtod("1234567890.1234567890123"),
    "ignored digits after the decimal point")
  PASS(matchesStrtod("18446744073709551616e2"),
    "ignored integer digits with a positive exponent")
  PASS(matchesStrtod("18446744073709551616e-2"),
    "ignored integer digits with a negative exponent")

  sc = [NSScanner scannerWithString: @"18446744073709551616"];
  PASS([sc scanDouble: &d] && fabs(d - 1.8446744073709552e19) < 1e5,
    "scanDouble: gives the value in the original report")
  PASS(fabs([@"18446744073709551616" doubleValue] - 1.8446744073709552e19)
    < 1e5, "-[NSString doubleValue] gives the same value")

  END_SET("NSScanner scanDouble: long mantissas")
  return 0;
}
