include "Types.dfy"

// Prices are integers in units of 1e-8 (the DB uses DECIMAL(10,8)); the JS
// adapter converts at the boundary.
module Orders {
  import opened Types

  // A client-supplied order line. Only menuId is trusted; the claimed
  // description and price are carried along but never used (see the ensures
  // on PriceItems, which mention only the menu).
  datatype ItemReq = ItemReq(menuId: int, claimedDescription: string, claimedPrice: int)
  datatype PricedItem = PricedItem(menuId: int, description: string, price: nat)
  type Menu = map<int, (string, nat)>

  predicate AllInMenu(items: seq<ItemReq>, menu: Menu) {
    forall i :: 0 <= i < |items| ==> items[i].menuId in menu
  }

  // Price and description come from the menu, never from the client.
  function PriceItems(items: seq<ItemReq>, menu: Menu): (r: Result<seq<PricedItem>>)
    ensures r.Failure? <==> !AllInMenu(items, menu)
    ensures r.Success? ==>
      |r.value| == |items| &&
      forall i :: 0 <= i < |items| ==>
        r.value[i].menuId == items[i].menuId &&
        r.value[i].description == menu[items[i].menuId].0 &&
        r.value[i].price == menu[items[i].menuId].1
  {
    if |items| == 0 then Success([])
    else if items[0].menuId !in menu then Failure("unknown menu item")
    else
      var rest := PriceItems(items[1..], menu);
      if rest.Failure? then
        assert !AllInMenu(items[1..], menu);
        assert exists i :: 0 <= i < |items[1..]| && items[1..][i].menuId !in menu;
        var i :| 0 <= i < |items[1..]| && items[1..][i].menuId !in menu;
        assert items[1..][i] == items[i+1];
        Failure("unknown menu item")
      else
        var m := menu[items[0].menuId];
        Success([PricedItem(items[0].menuId, m.0, m.1)] + rest.value)
  }

  function Sum(s: seq<nat>): nat {
    if |s| == 0 then 0 else Sum(s[..|s|-1]) + s[|s|-1]
  }

  function Prices(items: seq<PricedItem>): seq<nat> {
    seq(|items|, i requires 0 <= i < |items| => items[i].price)
  }

  // Total of an order = sum of its item prices.
  method Total(items: seq<PricedItem>) returns (total: nat)
    ensures total == Sum(Prices(items))
  {
    total := 0;
    var i := 0;
    while i < |items|
      invariant 0 <= i <= |items|
      invariant total == Sum(Prices(items[..i]))
    {
      assert Prices(items[..i+1]) == Prices(items[..i]) + [items[i].price];
      assert Prices(items[..i+1])[..i] == Prices(items[..i]);
      total := total + items[i].price;
      i := i + 1;
    }
    assert items[..|items|] == items;
  }
}
