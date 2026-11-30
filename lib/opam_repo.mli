type t = Local of Fpath.t | Github of Github_repo.t

val pp : t Fmt.t

(* returns the URL of the remote for use with [git] commands *)
val git_remote : t -> string
val base_and_repo : t -> (string * string, [ `Msg of string ]) result
val default : t
