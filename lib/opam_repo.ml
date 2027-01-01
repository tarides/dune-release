type t = Local of Fpath.t | Github of Github_repo.t

let pp fmt = function
  | Local path -> Fpath.pp fmt path
  | Github gh -> Fmt.pf fmt "@[Github %a@]" Github_repo.pp gh

let git_remote = function
  | Local path -> Fpath.to_string path
  | Github gh -> Github_repo.https_uri gh

let base_and_repo = function
  | Local _ -> Error (`Msg "Not on Github")
  | Github { owner; repo } -> Ok (owner, repo)

let default = Github { owner = "ocaml"; repo = "opam-repository" }
