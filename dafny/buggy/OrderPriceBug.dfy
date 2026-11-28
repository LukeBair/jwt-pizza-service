// EXPECTED TO FAIL VERIFICATION.
// Models: src/database/database.js:196-209 (as of main), DB.addDinerOrder:
//   INSERT INTO orderItem (...) VALUES (orderId, menuId, item.description, item.price)
// Price and description are stored exactly as the client sent them. The
// ensures is the correct rule: they must equal the menu's.
include "../src/Types.dfy"

module OrderPriceBug {
  import opened Types

  datatype ClientItem = ClientItem(menuId: int, description: string, price: nat)
  type Menu = map<int, (string, nat)>

  function StoreItem(item: ClientItem, menu: Menu): (r: Result<ClientItem>)
    ensures r.Success? ==>
      item.menuId in menu &&
      r.value.description == menu[item.menuId].0 &&
      r.value.price == menu[item.menuId].1
  {
    if item.menuId in menu then Success(item) else Failure("unknown menu item")
  }
}
