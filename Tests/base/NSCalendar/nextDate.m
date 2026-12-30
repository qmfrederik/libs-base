/* nextDate.m - -nextDateAfterDate:matchingUnit:value:options:
 * The calendar is Gregorian, with the first weekday Sunday.  New York's clocks
 * skipped 02:00-03:00 on 2024-03-10.
 */
#import <Foundation/Foundation.h>
#import "Testing.h"

#if	defined(GS_USE_ICU)
#define	NSCALENDAR_SUPPORTED	GS_USE_ICU
#else
#define	NSCALENDAR_SUPPORTED	1 /* Assume Apple support */
#endif

#define	NONE	(-1.0e300)

static NSCalendar	*cal = nil;

static BOOL
next(NSTimeInterval from, NSCalendarUnit unit, NSInteger value,
  NSUInteger options, NSTimeInterval expected)
{
  NSDate	*date;

  date = [cal nextDateAfterDate: [NSDate dateWithTimeIntervalSince1970: from]
		   matchingUnit: unit
			  value: value
			options: options];
  if (expected == NONE)
    {
      return date == nil;
    }
  return date != nil && [date timeIntervalSince1970] == expected;
}

int
main(void)
{
  START_SET("NSCalendar next date matching a unit")
  if (!NSCALENDAR_SUPPORTED)
    SKIP("NSCalendar not supported\nThe ICU library was not available")

  cal = [[NSCalendar alloc]
    initWithCalendarIdentifier: NSCalendarIdentifierGregorian];
  [cal setTimeZone: [NSTimeZone timeZoneForSecondsFromGMT: 0]];
  [cal setFirstWeekday: 1];
  [cal setMinimumDaysInFirstWeek: 1];

  /* 1713184200 is Monday 2024-04-15 12:30. */
  PASS(next(1713184200, NSCalendarUnitHour, 13,
    NSCalendarMatchNextTime, 1713186000), "an hour later the same day")
  PASS(next(1713184200, NSCalendarUnitHour, 5,
    NSCalendarMatchNextTime, 1713243600), "an hour on the next day")
  PASS(next(1713157200, NSCalendarUnitHour, 5,
    NSCalendarMatchNextTime, 1713243600), "the start date is not a match")
  PASS(next(1713184200, NSCalendarUnitHour, 5,
    NSCalendarSearchBackwards, 1713157200), "an hour searching backwards")
  PASS(next(1713184200, NSCalendarUnitMinute, 31,
    NSCalendarMatchNextTime, 1713184260), "a minute")
  PASS(next(1713184200, NSCalendarUnitWeekday, 6,
    NSCalendarMatchNextTime, 1713484800), "a weekday")
  PASS(next(1713184200, NSCalendarUnitWeekOfYear, 17,
    NSCalendarMatchNextTime, 1713657600), "a week of the year")
  PASS(next(1713184200, NSCalendarUnitMonth, 3,
    NSCalendarMatchNextTime, 1740787200), "a month in the next year")
  PASS(next(1713184200, NSCalendarUnitYear, 2025,
    NSCalendarMatchNextTime, 1735689600), "a later year")
  PASS(next(1713184200, NSCalendarUnitYear, 2023,
    NSCalendarMatchNextTime, NONE), "an earlier year is not found")
  PASS(next(1711929600, NSCalendarUnitDay, 31,
    NSCalendarMatchNextTime, 1714521600),
    "a day missing from April is replaced by 1 May")
  PASS(next(1711929600, NSCalendarUnitDay, 31,
    NSCalendarMatchPreviousTimePreservingSmallerUnits, 1714435200),
    "a day missing from April is replaced by 30 April")
  PASS(next(1711929600, NSCalendarUnitDay, 31,
    NSCalendarMatchStrictly, 1717113600),
    "a day missing from April is skipped when matching strictly")
  PASS(next(1713184200, NSCalendarUnitHour, 24,
    NSCalendarMatchNextTime, NONE), "there is no hour 24")

  [cal setTimeZone: [NSTimeZone timeZoneWithName: @"America/New_York"]];
  PASS(next(1710003600, NSCalendarUnitHour, 2,
    NSCalendarMatchNextTime, 1710054000),
    "an hour in a daylight saving gap is replaced by the next time")
  PASS(next(1710003600, NSCalendarUnitHour, 2,
    NSCalendarMatchStrictly, 1710136800),
    "an hour in a daylight saving gap is skipped when matching strictly")

  RELEASE(cal);
  END_SET("NSCalendar next date matching a unit")
  return 0;
}
