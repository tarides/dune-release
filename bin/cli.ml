(*---------------------------------------------------------------------------
   Copyright (c) 2016 Daniel C. Bünzli. All rights reserved.
   Distributed under the ISC license, see terms at the end of the file.
   %%NAME%% %%VERSION%%
  ---------------------------------------------------------------------------*)

let format_linebreaks s = String.split_on_char '\n' s |> String.concat "\n  "

open Bos_setup
open Cmdliner
open Dune_release

(* Converters and arguments *)

let path_arg = Arg.conv Fpath.(of_string, pp)

let dir_path_arg =
  let dir_parse = Arg.(conv_parser dir) in
  let parse s = dir_parse s >>= Fpath.of_string in
  Arg.conv ~docv:"DIR" (parse, Fpath.pp)

let named f = Cmdliner.Term.(app (const f))
let config term = Cmdliner.Term.(app (const Dune_release.Config.Cli.make)) term

let config_opt term =
  let open Cmdliner.Term in
  app (const (Stdext.Option.map ~f:Dune_release.Config.Cli.make)) term

let tag =
  Arg.conv ~docv:"VCS_TAG" ((fun s -> Ok (Vcs.Tag.of_string s)), Vcs.Tag.pp)

let dist_tag =
  let doc =
    "The tag from which the distribution archive is or will be built."
  in
  named
    (fun x -> `Dist_tag x)
    Arg.(
      value & opt (some tag) None & info [ "t"; "tag" ] ~doc ~docv:"DIST_TAG")

let pkg_names =
  let doc =
    "The names $(docv) of the opam packages to release. If absent provided by \
     the $(b,*.opam) files present in the current directory."
  in
  let docv = "PKG_NAMES" in
  named
    (fun x -> `Package_names x)
    Arg.(value & opt (list string) [] & info [ "p"; "pkg-names" ] ~doc ~docv)

let version =
  Arg.conv ~docv:"An OPAM compatible version string"
    ((fun s -> Ok (Version.of_string s)), Version.pp)

let pkg_version =
  let doc =
    "The version $(docv) of the opam package. If absent it is guessed from the \
     tag."
  in
  let docv = "PKG_VERSION" in
  named
    (fun x -> `Package_version x)
    Arg.(
      value & opt (some version) None & info [ "V"; "pkg-version" ] ~doc ~docv)

let opam =
  let doc =
    "The opam file to use. If absent uses the default opam file mentioned in \
     the package description."
  in
  let docv = "FILE" in
  named
    (fun x -> `Opam x)
    Arg.(value & opt (some path_arg) None & info [ "opam" ] ~doc ~docv)

let token =
  let doc =
    "The github token to use. The regular case is to have a locally store the \
     github token that $(b,dune-release) can automatically use and to not set \
     this option. This option is used to override the local configuration \
     token for example as part of a Github Actions workflow where the github \
     token is provided through an environment variable."
  in
  let docv = "TOKEN" in
  let env = Cmd.Env.info "DUNE_RELEASE_GITHUB_TOKEN" in
  let arg =
    Arg.(value & opt (some string) None & info [ "token" ] ~doc ~docv ~env)
  in
  named (fun x -> `Token x) (config_opt arg)

let keep_v =
  let doc = "Do not drop the initial 'v' in the version string." in
  let arg = Arg.(value & flag & info [ "keep-v" ] ~doc) in
  named (fun x -> `Keep_v x) (config arg)

let no_auto_open =
  let doc = "Do not open a browser to view the new pull-request." in
  let arg = Arg.(value & flag & info [ "no-auto-open" ] ~doc) in
  named (fun x -> `No_auto_open x) (config arg)

let dist_file =
  let doc =
    "The package distribution archive. If absent the file \
     $(i,BUILD_DIR)/$(i,NAME)-$(i,VERSION).tbz (see options $(b,--build-dir), \
     $(b,--dist-name) and $(b,--dist-version))."
  in
  let docv = "FILE" in
  named
    (fun x -> `Dist_file x)
    Arg.(value & opt (some path_arg) None & info [ "dist-file" ] ~doc ~docv)

let dist_opam =
  let doc =
    "opam file to use for the distribution. If absent uses the opam file \
     mentioned in the package description that corresponds to the distribution \
     package name $(i,NAME) (see option $(b,--dist-name))."
  in
  let docv = "FILE" in
  named
    (fun x -> `Dist_opam x)
    Arg.(value & opt (some path_arg) None & info [ "dist-opam" ] ~doc ~docv)

let dist_uri =
  let doc =
    "The distribution archive URI on the WWW. By default, this value is \
     collected from the result of $(b,dune-release publish) or inferred from \
     the package description. Use this option to override this behaviour. \
     Useful if you have a custom release workflow or if your project is not \
     hosted on Github for example."
  in
  let docv = "URI" in
  named
    (fun x -> `Dist_uri x)
    Arg.(value & opt (some string) None & info [ "dist-uri" ] ~doc ~docv)

let readme =
  let doc =
    "The readme to use. If absent, provided by the package description."
  in
  let docv = "FILE" in
  named
    (fun x -> `Readme x)
    Arg.(value & opt (some path_arg) None & info [ "readme" ] ~doc ~docv)

let change_log =
  let doc =
    "The change log to use. If absent, provided by the package description."
  in
  let docv = "FILE" in
  named
    (fun x -> `Change_log x)
    Arg.(value & opt (some path_arg) None & info [ "change-log" ] ~doc ~docv)

let build_dir =
  let doc =
    "Specifies the build directory $(docv). If absent, provided by the package \
     description."
  in
  let docv = "BUILD_DIR" in
  named
    (fun x -> `Build_dir x)
    Arg.(value & opt (some path_arg) None & info [ "build-dir" ] ~doc ~docv)

let publish_msg =
  let doc =
    "The publication message $(docv). Defaults to the change log of the last \
     version (see $(b,dune-release log -l))."
  in
  let docv = "MSG" in
  named
    (fun x -> `Publish_msg x)
    Arg.(value & opt (some string) None & info [ "m"; "message" ] ~doc ~docv)

let dry_run =
  let doc =
    "Don't actually perform any action, just show what would be done."
  in
  named (fun x -> `Dry_run x) Arg.(value & flag & info [ "dry-run" ] ~doc)

let draft =
  let doc =
    "Produce a draft release that cannot be merged accidentally and has to be \
     undrafted before proceeding with the actual release. $(b,Warning:) This \
     feature is experimental."
  in
  named (fun x -> `Draft x) Arg.(value & flag & info [ "draft" ] ~doc)

let skip_pr =
  let doc = "Skip opening the pull request when submitting." in
  named (fun x -> `Skip_pr x) Arg.(value & flag & info [ "skip-pr" ] ~doc)

let prerelease =
  let doc =
    "Produce a release that is marked as prerelease on the Github release."
  in
  named (fun x -> `Prerelease x) Arg.(value & flag & info [ "prerelease" ] ~doc)

let yes =
  let doc = "Do not prompt for confirmation and keep going instead" in
  named (fun x -> `Yes x) Arg.(value & flag & info [ "y"; "yes" ] ~doc)

let include_submodules =
  let doc = "Include git submodules into the distribution archive" in
  named
    (fun x -> `Include_submodules x)
    Arg.(value & flag & info [ "include-submodules" ] ~doc)

let user =
  let doc =
    "the name of the GitHub account where to push new opam-repository \
     branches. " ^ Deprecate.Config_user.option_doc
  in
  named
    (fun x -> `User x)
    Arg.(
      value & opt (some string) None & info [ "u"; "user" ] ~doc ~docv:"USER")

let local_repo =
  let doc = "Location of the local fork of opam-repository" in
  let env = Cmd.Env.info "DUNE_RELEASE_LOCAL_REPO" in
  let arg =
    Arg.(
      value
      & opt (some dir_path_arg) None
      & info ~env [ "l"; "local-repo" ] ~doc ~docv:"PATH")
  in
  named (fun x -> `Local_repo x) (config_opt arg)

let remote_repo =
  let doc = "Location of the remote fork of opam-repository" in
  let env = Cmd.Env.info "DUNE_RELEASE_REMOTE_REPO" in
  let arg =
    Arg.(
      value
      & opt (some string) None
      & info ~env [ "r"; "remote-repo" ] ~doc ~docv:"URI")
  in
  named (fun x -> `Remote_repo x) (config_opt arg)

let dev_repo =
  let doc = "Location of the dev repo of the current package" in
  let env = Cmd.Env.info "DUNE_RELEASE_DEV_REPO" in
  let arg =
    Arg.(
      value & opt (some string) None & info ~env [ "dev-repo" ] ~doc ~docv:"URI")
  in
  named (fun x -> `Dev_repo x) arg

let gh_user_repo_or_uri =
  let parser s =
    match Github_repo.from_uri s with
    | Some gh -> Ok (Opam_repo.Github gh)
    | None -> (
        let p = Fpath.v s in
        match OS.Dir.exists p with
        | Error (`Msg m) -> Error m
        | Ok true -> Ok (Local p)
        | Ok false -> (
            match String.cut ~sep:"/" s with
            | None -> Error "Need to separate repo owner and repo with a '/'"
            | Some ("", _) -> Error "No repository owner detected"
            | Some (_, "") -> Error "No repository detected"
            | Some (owner, repo) -> Ok (Github { owner; repo })))
  in
  let pp = Opam_repo.pp in
  Arg.Conv.make ~docv:"GH_USER_REPO_OR_URI" ~parser ~pp ()

let opam_repo =
  let doc =
    "The Github opam-repository to which packages should be released. Use this \
     to release to a custom repo. Useful for testing purposes."
  in
  let env = Cmd.Env.info "DUNE_RELEASE_OPAM_REPO" in
  named
    (fun x -> `Opam_repo x)
    Arg.(
      value
      & opt (some gh_user_repo_or_uri) None
      & info ~env [ "opam-repo" ] ~doc)

let skip_lint =
  let doc = "Do not lint the archive distribution." in
  named (fun x -> `Skip_lint x) Arg.(value & flag & info [ "skip-lint" ] ~doc)

let skip_build =
  let doc = "Do not try to build the package from the archive." in
  named (fun x -> `Skip_build x) Arg.(value & flag & info [ "skip-build" ] ~doc)

let skip_tests =
  let doc =
    "Do not try to build and run the package tests from the archive. Implied \
     by $(b,--skip-build)."
  in
  named (fun x -> `Skip_tests x) Arg.(value & flag & info [ "skip-tests" ] ~doc)

let skip_change_log =
  let doc = "Do not check that the change log can be parsed" in
  named
    (fun x -> `Skip_change_log x)
    Arg.(value & flag & info [ "skip-change-log" ] ~doc)

let keep_build_dir =
  let doc =
    "Keep the distribution build directory after successful archival."
  in
  named
    (fun x -> `Keep_build_dir x)
    Arg.(value & flag & info [ "keep-build-dir" ] ~doc)

(* Terms *)

(* The header of [Logs_fmt.reporter], with the [.exe] suffix Windows gives
   the executable name removed. *)
let pp_exec_header =
  let exec =
    let name =
      match Array.length Sys.argv with
      | 0 -> Filename.basename Sys.executable_name
      | _ -> Filename.basename Sys.argv.(0)
    in
    match Filename.chop_suffix_opt ~suffix:".exe" name with
    | Some name -> name
    | None -> name
  in
  let pp_h ppf style h =
    Fmt.pf ppf "%s: [%a] " exec Fmt.(styled style string) h
  in
  fun ppf (level, h) ->
    match level with
    | Logs.App -> Logs_fmt.pp_header ppf (level, h)
    | Logs.Error ->
        pp_h ppf Logs_fmt.err_style (Option.value h ~default:"ERROR")
    | Logs.Warning ->
        pp_h ppf Logs_fmt.warn_style (Option.value h ~default:"WARNING")
    | Logs.Info -> pp_h ppf Logs_fmt.info_style (Option.value h ~default:"INFO")
    | Logs.Debug ->
        pp_h ppf Logs_fmt.debug_style (Option.value h ~default:"DEBUG")

let reporter () = Logs_fmt.reporter ~pp_header:pp_exec_header ~app:Fmt.stdout ()

let setup style_renderer log_level cwd =
  Fmt_tty.setup_std_outputs ?style_renderer ();
  Logs.set_level log_level;
  Logs.set_reporter (reporter ());
  Logs.info (fun m -> m "dune-release %%VERSION%% running");
  match cwd with
  | None -> `Ok ()
  | Some dir -> (
      match OS.Dir.set_current dir with
      | Ok () -> `Ok ()
      | Error (`Msg m) -> `Error (false, m))

(* use cmdliner evaluation error *)

let setup =
  let style_renderer =
    let env = Cmd.Env.info "DUNE_RELEASE_COLOR" in
    Fmt_cli.style_renderer ~docs:Manpage.s_common_options ~env ()
  in
  let log_level =
    let env = Cmd.Env.info "DUNE_RELEASE_VERBOSITY" in
    Logs_cli.level ~docs:Manpage.s_common_options ~env ()
  in
  let cwd =
    let doc = "Change to directory $(docv) before doing anything." in
    let docv = "DIR" in
    Arg.(
      value
      & opt (some path_arg) None
      & info [ "C"; "pkg-dir" ] ~docs:Manpage.s_common_options ~doc ~docv)
  in
  Term.(ret (const setup $ style_renderer $ log_level $ cwd))

(* Error handling *)

let warn_if_vcs_dirty msg =
  Vcs.get () >>= fun repo ->
  Vcs.is_dirty repo >>= function
  | false -> Ok ()
  | true ->
      Logs.warn (fun m -> m "The repo is %a. %a" Text.Pp.dirty () Fmt.text msg);
      Ok ()

let handle_error = function
  | Ok 0 -> if Logs.err_count () > 0 then 3 else 0
  | Ok n -> n
  | Error _ as r ->
      Logs.on_error
        ~pp:(fun fmt (`Msg msg) ->
          format_linebreaks msg |> Format.pp_print_string fmt)
        ~use:(fun (`Msg _) -> 3)
        r

let exits =
  Cmd.Exit.info 3 ~doc:"on indiscriminate errors reported on stderr."
  :: Cmd.Exit.defaults

(*---------------------------------------------------------------------------
   Copyright (c) 2016 Daniel C. Bünzli

   Permission to use, copy, modify, and/or distribute this software for any
   purpose with or without fee is hereby granted, provided that the above
   copyright notice and this permission notice appear in all copies.

   THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
   WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
   MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
   ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
   WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
   ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
   OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
  ---------------------------------------------------------------------------*)
