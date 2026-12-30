#import "Testing.h"
#import <Foundation/NSAutoreleasePool.h>
#import <Foundation/NSDate.h>

int main()
{
  NSAutoreleasePool   *arp = [NSAutoreleasePool new];
  NSDate *cdate, *date1, *date2;
  NSComparisonResult comp;
  
  cdate = [NSCalendarDate date];
  
  comp = [cdate compare: [NSDate distantFuture]];
  PASS(comp == NSOrderedAscending, "+distantFuture is in the future");
  
  comp = [cdate compare: [NSDate distantPast]];
  PASS(comp == NSOrderedDescending, "+distantPast is in the past");
  
  date1 = [NSDate dateWithTimeIntervalSinceNow: -600];
  date2 = [cdate earlierDate: date1];
  PASS(date1 == date2, "-earlierDate works for different dates");
  
  date2 = [cdate laterDate: date1];
  PASS(cdate == date2, "-laterDate works for different dates");
  
  date1 = [NSDate dateWithTimeIntervalSinceReferenceDate:
    [cdate timeIntervalSinceReferenceDate]];

  date2 = [cdate earlierDate: date1];
  PASS(cdate == date2, "-earlierDate works for equal dates");

  date2 = [date1 earlierDate: cdate];
  PASS(date1 == date2, "-earlierDate works for equal dates swapped");
  
  date2 = [cdate laterDate: date1];
  PASS(cdate == date2, "-laterDate works for equal dates");

  date2 = [date1 laterDate: cdate];
  PASS(date1 == date2, "-laterDate works for equal dates swapped");
  
  date2 = [date1 addTimeInterval: 0];
  PASS ([date1 isEqualToDate:date2], "-isEqualToDate works");

  cdate = [[[NSCalendarDate alloc] initWithYear: 2000 month: 1 day: 2
    hour: 3 minute: 4 second: 5
    timeZone: [NSTimeZone timeZoneForSecondsFromGMT: 0]] autorelease];
  [cdate setCalendarFormat: @"%Y"];
  date2 = [[cdate copy] autorelease];
  [cdate setCalendarFormat: @"%d"];
  [cdate setTimeZone: [NSTimeZone timeZoneForSecondsFromGMT: 3600]];
  PASS(date2 != cdate && [date2 isEqualToDate: cdate],
    "-copy makes another date for the same moment");
  PASS_EQUAL([(NSCalendarDate*)date2 calendarFormat], @"%Y",
    "a copy keeps its calendar format");
  PASS([[(NSCalendarDate*)date2 timeZone] secondsFromGMT] == 0,
    "a copy keeps its time zone");

  
  [arp release]; arp = nil;
  return 0;
}

