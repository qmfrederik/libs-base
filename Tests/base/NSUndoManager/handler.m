#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"

#ifndef __has_feature
# define __has_feature(x) 0
#endif

#if __has_feature(blocks)
static void	removeItem(NSUndoManager *um, NSMutableArray *a, NSString *s);

static void
addItem(NSUndoManager *um, NSMutableArray *a, NSString *s)
{
  [a addObject: s];
  [um registerUndoWithTarget: a handler: ^(id target) {
    removeItem(um, target, s);
  }];
}

static void
removeItem(NSUndoManager *um, NSMutableArray *a, NSString *s)
{
  [a removeObject: s];
  [um registerUndoWithTarget: a handler: ^(id target) {
    addItem(um, target, s);
  }];
}
#endif

int
main()
{
  START_SET("NSUndoManager block handlers")
#if __has_feature(blocks)
  NSUndoManager		*um = AUTORELEASE([NSUndoManager new]);
  NSMutableArray	*a = [NSMutableArray array];
  NSArray		*both = [NSArray arrayWithObjects: @"x", @"y", nil];
  NSUInteger		count;

  [um setGroupsByEvent: NO];

  PASS_EXCEPTION([um registerUndoWithTarget: a handler: ^(id t) {}],
    NSInternalInconsistencyException,
    "a handler cannot be registered outside a group")

  count = [a retainCount];
  [um beginUndoGrouping];
  addItem(um, a, @"x");
  addItem(um, a, [NSString stringWithFormat: @"%@", @"y"]);
  [um endUndoGrouping];
  PASS([a retainCount] == count, "the target is not retained")
  PASS([um canUndo], "a registered handler can be undone")

  [um undo];
  PASS([a count] == 0, "undo calls the handlers with the target")
  PASS([um canRedo], "handlers registered while undoing can be redone")
  [um redo];
  PASS_EQUAL(a, both, "redo calls those handlers")
  [um undo];
  PASS([a count] == 0, "and they can be undone again")

  [um removeAllActions];
  [um beginUndoGrouping];
  addItem(um, a, @"x");
  [um endUndoGrouping];
  [um removeAllActionsWithTarget: a];
  PASS(![um canUndo], "handlers are removed with their target")

  [um beginUndoGrouping];
  [um disableUndoRegistration];
  addItem(um, a, @"z");
  [um enableUndoRegistration];
  [um endUndoGrouping];
  PASS(![um canUndo], "nothing is registered while registration is disabled")
#else
  SKIP("No blocks support in the compiler.")
#endif
  END_SET("NSUndoManager block handlers")
  return 0;
}
