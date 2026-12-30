#import <Foundation/Foundation.h>
#import "Testing.h"
#import "ObjectTesting.h"
#import "GNUstepBase/GSConfig.h"

static NSXMLDocument *
parse(NSString *string)
{
  return AUTORELEASE([[NSXMLDocument alloc] initWithXMLString: string
                                                      options: 0
                                                        error: NULL]);
}

static NSUInteger
walk(NSXMLNode *node)
{
  NSUInteger	count = 0;

  while (node != nil)
    {
      count++;
      node = [node nextNode];
    }
  return count;
}

int
main()
{
  START_SET("NSXMLNode entity references")
#if !GS_USE_LIBXML
  SKIP("library built without libxml2")
#else
  NSString	*xml = @"<!DOCTYPE a [<!ENTITY e \"value\">]><a x=\"&e;\">&e;</a>";

  ENTER_POOL
  NSXMLDocument	*document = parse(xml);
  NSXMLElement	*root = [document rootElement];
  NSXMLNode	*ref;
  NSXMLElement	*copy;

  PASS([root childCount] == 1, "the reference is a child of the element")
  ref = [root childAtIndex: 0];
  PASS(ref != nil && [ref kind] == NSXMLTextKind,
    "a reference is a text node")
  PASS_EQUAL([ref stringValue], @"value", "with the value of the entity")
  PASS_EQUAL([ref XMLString], @"&e;", "and is written as a reference")
  PASS([ref childCount] == 0 && [ref children] == nil,
    "it has no children")
  PASS([ref parent] == root, "its parent is the element")
  PASS_RUNS(walk(document), "the document can be traversed")
  PASS_EQUAL([root stringValue], @"value", "the element has the value")

  copy = AUTORELEASE([root copy]);
  PASS(walk(copy) > 1, "a copy of the element can be traversed")

  [ref detach];
  PASS([root childCount] == 0, "a reference can be detached")
  [root addChild: ref];
  PASS_EQUAL([root XMLString], @"<a x=\"&e;\">&e;</a>", "and added again")

  [root detach];
  PASS(walk(root) > 1, "a detached element can be traversed")
  LEAVE_POOL

  ENTER_POOL
  NSXMLDocument	*document = parse(xml);
  PASS_RUNS([[document DTD] entityDeclarationForName: @"e"],
    "the declaration of an entity can be got")
  LEAVE_POOL

  NSXMLNode	*declaration;

  ENTER_POOL
  declaration = RETAIN([[parse(xml) DTD] entityDeclarationForName: @"e"]);
  LEAVE_POOL
  PASS_EQUAL([declaration name], @"e", "a declaration outlives its document")
  RELEASE(declaration);

  ENTER_POOL
  NSString	*declared = @"<!DOCTYPE a ["
    @"<!ELEMENT a ANY><!ATTLIST a x CDATA #IMPLIED>"
    @"<!ENTITY e \"<b>v</b>\">]><a x=\"1\">&e;<c/>&e;</a>";
  int		i;

  for (i = 0; i < 100; i++)
    {
      ENTER_POOL
      NSXMLDocument	*document = parse(declared);

      walk(document);
      walk(document);
      LEAVE_POOL
    }
  PASS(1, "documents with declarations can be traversed and released")
  LEAVE_POOL
#endif
  END_SET("NSXMLNode entity references")
  return 0;
}
