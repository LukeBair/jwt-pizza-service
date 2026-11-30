import Lean.Data.Json
import VerifiedCore
open Lean

/-! Unverified glue: JSON-lines protocol around the verified functions.
Request:  {"id": <any>, "op": "<name>", "args": {...}}
Response: {"id": <same>, "ok": true, "result": ...} | {"id": ..., "ok": false, "error": "..."} -/

def arg {α : Type} [FromJson α] (args : Json) (k : String) : Except String α :=
  args.getObjValAs? α k

def dispatch (op : String) (a : Json) : Except String Json := do
  match op with
  | "canDeleteFranchise" => return toJson (canDeleteFranchise (← arg a "user"))
  | "canUpdateUser" => return toJson (canUpdateUser (← arg a "caller") (← arg a "targetId"))
  | "canDeleteUser" => return toJson (canDeleteUser (← arg a "caller"))
  | "canListUsers" => return toJson (canListUsers (← arg a "caller"))
  | "canCreateFranchise" => return toJson (canCreateFranchise (← arg a "caller"))
  | "canAddMenuItem" => return toJson (canAddMenuItem (← arg a "caller"))
  | "canViewUserFranchises" => return toJson (canViewUserFranchises (← arg a "caller") (← arg a "userId"))
  | "canManageStore" =>
    return toJson (canManageStore (← arg a "caller") (← arg a "franchiseExists") (← arg a "adminIds"))
  | "passwordProvided" => return toJson (passwordProvidedStr (← arg a "password"))
  | "loginAllowed" => return toJson (loginAllowed (← arg a "passwordProvided") (← arg a "hashMatches"))
  | "tokenSignature" =>
    match tokenSignatureStr (← arg a "token") with
    | some s => return toJson s
    | none => return Json.null
  | "clampPage" => return toJson (clampPage (← arg a "page"))
  | "clampPage1" => return toJson (clampPage1 (← arg a "page"))
  | "clampLimit" => return toJson (clampLimit (← arg a "limit"))
  | "offset0" => return toJson (offset0 (← arg a "page") (← arg a "limit"))
  | "offset1" => return toJson (offset1 (← arg a "page") (← arg a "limit"))
  | "splitPage" =>
    let rows : List Json ← arg a "rows"
    let limit : Nat ← arg a "limit"
    let (page, more) := splitPage rows limit
    return Json.mkObj [("rows", toJson page), ("more", toJson more)]
  | "priceItems" =>
    let items : List ItemReq ← arg a "items"
    let menu : Menu ← arg a "menu"
    match priceItems items menu with
    | .success r => return Json.mkObj [("ok", true), ("items", toJson r)]
    | .failure _ => return Json.mkObj [("ok", false)]
  | "orderTotal" =>
    let items : List PricedItem ← arg a "items"
    return toJson (total items)
  | other => throw s!"unknown op: {other}"

def handle (line : String) : Json :=
  match Json.parse line with
  | .error e => Json.mkObj [("id", Json.null), ("ok", false), ("error", s!"bad json: {e}")]
  | .ok req =>
    let id := (req.getObjVal? "id").toOption.getD Json.null
    let r : Except String Json := do
      let op : String ← req.getObjValAs? String "op"
      let args := (req.getObjVal? "args").toOption.getD (Json.mkObj [])
      dispatch op args
    match r with
    | .ok v => Json.mkObj [("id", id), ("ok", true), ("result", v)]
    | .error e => Json.mkObj [("id", id), ("ok", false), ("error", e)]

partial def loop (stdin stdout : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return  -- EOF
  let line := line.trimAscii.toString
  if !line.isEmpty then
    stdout.putStrLn (handle line).compress
    stdout.flush
  loop stdin stdout

def main : IO Unit := do
  loop (← IO.getStdin) (← IO.getStdout)
