import Lean.Data.Json
open Lean

/-- Shared types for the verified core (mirrors dafny/src/Types.dfy). -/
inductive Role where
  | diner | franchisee | admin
  deriving DecidableEq, ToJson, FromJson

/-- Minimal view of an authenticated user: only what decisions depend on. -/
structure User where
  id : Int
  roles : List Role
  deriving ToJson, FromJson

/-- Mirrors Dafny's `Result<T>`. -/
inductive Result (α : Type) where
  | failure (msg : String)
  | success (value : α)

def Result.isFailure {α : Type} : Result α → Bool
  | .failure _ => true
  | .success _ => false
