#import "ObjectTesting.h"
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSByteCountFormatter.h>

int main()
{
  START_SET("NSByteCountFormatter format validation");

  NSByteCountFormatter *formatter;
  NSString *result;

  formatter = AUTORELEASE([[NSByteCountFormatter alloc] init]);
  [formatter setCountStyle: NSByteCountFormatterCountStyleBinary];
  [formatter setAllowsNonnumericFormatting: YES];

  // Test zero bytes
  result = [formatter stringFromByteCount: 0];
  PASS([result rangeOfString: @"Zero"].location != NSNotFound ||
       [result rangeOfString: @"0"].location != NSNotFound,
       "Zero bytes shows 'Zero' or '0'");

  // Test bytes (< 1024)
  result = [formatter stringFromByteCount: 500];
  PASS([result rangeOfString: @"500"].location != NSNotFound &&
       ([result rangeOfString: @"byte"].location != NSNotFound ||
        [result rangeOfString: @"B"].location != NSNotFound),
       "500 bytes format includes number and 'bytes' or 'B'");

  // Test KB (1024)
  result = [formatter stringFromByteCount: 1024];
  PASS([result rangeOfString: @"1"].location != NSNotFound &&
       [result rangeOfString: @"KB"].location != NSNotFound,
       "1024 bytes shows as '1 KB'");

  // Test MB
  result = [formatter stringFromByteCount: 1048576]; // 1 MB
  PASS([result rangeOfString: @"1"].location != NSNotFound &&
       [result rangeOfString: @"MB"].location != NSNotFound,
       "1 MB format correct");

  // Test GB
  result = [formatter stringFromByteCount: 1073741824]; // 1 GB
  PASS([result rangeOfString: @"1"].location != NSNotFound &&
       [result rangeOfString: @"GB"].location != NSNotFound,
       "1 GB format correct");

  // Test fractional values round up
  result = [formatter stringFromByteCount: 1536]; // 1.5 KB
  PASS([result rangeOfString: @"2"].location != NSNotFound &&
       [result rangeOfString: @"KB"].location != NSNotFound,
       "1.5 KB rounds to 2 KB");

  // Test decimal style (1000 bytes = 1 KB in decimal)
  [formatter setCountStyle: NSByteCountFormatterCountStyleDecimal];
  result = [formatter stringFromByteCount: 1000];
  PASS([result rangeOfString: @"1"].location != NSNotFound &&
       ([result rangeOfString: @"KB"].location != NSNotFound ||
        [result rangeOfString: @"kB"].location != NSNotFound ||
        [result rangeOfString: @"bytes"].location != NSNotFound ||
        [result rangeOfString: @"B"].location != NSNotFound),
       "1000 bytes in decimal produces valid output");

  // Test that binary and decimal units differ
  [formatter setCountStyle: NSByteCountFormatterCountStyleBinary];
  NSString *binary1000 = [formatter stringFromByteCount: 1000];
  [formatter setCountStyle: NSByteCountFormatterCountStyleDecimal];
  NSString *decimal1000 = [formatter stringFromByteCount: 1000];
  PASS(![binary1000 isEqualToString: decimal1000],
       "Binary and decimal styles format 1000 differently");

  // File style counts in thousands and shows fractions of MB and larger
  [formatter setCountStyle: NSByteCountFormatterCountStyleFile];
  PASS_EQUAL([formatter stringFromByteCount: 1000], @"1 KB",
    "1000 bytes is 1 KB in file style");
  PASS_EQUAL([formatter stringFromByteCount: 1500000], @"1.5 MB",
    "MB keeps a fraction digit");
  PASS_EQUAL([formatter stringFromByteCount: 2400000000LL], @"2.4 GB",
    "GB keeps fraction digits without trailing zeros");
  PASS_EQUAL([formatter stringFromByteCount: 2000000], @"2 MB",
    "a whole number of MB has no fraction");
  [formatter setZeroPadsFractionDigits: YES];
  PASS_EQUAL([formatter stringFromByteCount: 2400000000LL], @"2.40 GB",
    "zero padding keeps trailing zeros");
  [formatter setZeroPadsFractionDigits: NO];

  [formatter setCountStyle: NSByteCountFormatterCountStyleMemory];
  PASS_EQUAL([formatter stringFromByteCount: 1000], @"1000 bytes",
    "1000 bytes is below 1 KB in memory style");
  PASS_EQUAL([formatter stringFromByteCount: 1572864], @"1.5 MB",
    "memory style counts in multiples of 1024");

  END_SET("NSByteCountFormatter format validation");
  return 0;
}
