// Shared types for the verified core.
module Types {
  datatype Role = Diner | Franchisee | Admin

  // Minimal view of an authenticated user: only what decisions depend on.
  datatype User = User(id: int, roles: set<Role>)

  datatype Option<T> = None | Some(value: T)

  datatype Result<T> = Failure(msg: string) | Success(value: T)
}
