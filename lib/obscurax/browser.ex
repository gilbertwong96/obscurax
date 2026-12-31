defmodule Obscurax.Browser do
  @moduledoc """
  Launches an obscura browser instance.

  A browser owns a shared cookie jar and spawns pages. Each `Obscurax.Page`
  gets its own OS thread and V8 isolate, so multiple pages from the same
  browser run in parallel.

  ## Options

    * `:stealth` — enable stealth mode (default: `false`)
    * `:stealth_platform` — the OS family the identity claims: `:windows` (the
      family a browser without this option already claims), `:macos`, `:linux`,
      or `:host` for the platform the NIF was built for. It rewrites
      `navigator.platform`, the client-hint platform and — unless `:user_agent`
      is given — the User-Agent to that family's. Passing `:user_agent` keeps
      your UA while the platform follows this option, so supply a matching UA
      if the page must tell one story. The transport is untouched.
    * `:proxy` — proxy URL string, e.g. `"socks5://127.0.0.1:1080"`. A URL the
      engine cannot parse or route comes back as
      `{:error, %Obscurax.Error{kind: :invalid_proxy}}` instead of quietly
      connecting directly.
    * `:user_agent` — custom User-Agent header
    * `:storage_dir` — directory for persistent storage
    * `:allow_file_access` — allow navigation to `file://` URLs, for local HTML
      testing (default: `false`). A page can never navigate itself from a web
      origin into `file://`, regardless of this option.

  ## Example

      {:ok, browser} = Obscurax.Browser.new(stealth: true)
      {:ok, page} = Obscurax.Browser.new_page(browser)
      store = Obscurax.Browser.cookies(browser)
  """

  @type t :: %__MODULE__{ref: reference()}

  defstruct [:ref]

  alias Obscurax.Nif

  @stealth_platforms ~w(windows macos linux host)a

  @spec new(keyword()) :: {:ok, t()} | {:error, Obscurax.Error.t()}
  def new(opts \\ []) do
    opts_map = %{
      stealth: Keyword.get(opts, :stealth, false),
      stealth_platform: stealth_platform!(Keyword.get(opts, :stealth_platform)),
      proxy: Keyword.get(opts, :proxy),
      user_agent: Keyword.get(opts, :user_agent),
      storage_dir: Keyword.get(opts, :storage_dir),
      allow_file_access: Keyword.get(opts, :allow_file_access, false)
    }

    case Nif.browser_new(opts_map) do
      {:ok, ref} -> {:ok, %__MODULE__{ref: ref}}
      {:error, error} -> {:error, error}
    end
  end

  # Reject a typo here: the NIF parses the name with obscura's own FromStr and
  # would report an internal error long after the caller made the mistake.
  defp stealth_platform!(nil), do: nil

  defp stealth_platform!(platform) when platform in @stealth_platforms,
    do: Atom.to_string(platform)

  defp stealth_platform!(other) do
    raise ArgumentError,
          "expected :stealth_platform to be one of #{inspect(@stealth_platforms)}, " <>
            "got: #{inspect(other)}"
  end

  @spec new!(keyword()) :: t()
  def new!(opts \\ []) do
    case new(opts) do
      {:ok, browser} -> browser
      {:error, error} -> raise error
    end
  end

  @spec new_page(t()) :: {:ok, Obscurax.Page.t()} | {:error, Obscurax.Error.t()}
  def new_page(%__MODULE__{ref: ref}) do
    case Nif.browser_new_page(ref, self()) do
      {:ok, page_ref} -> {:ok, %Obscurax.Page{ref: page_ref}}
      {:error, error} -> {:error, error}
    end
  end

  @spec new_page!(t()) :: Obscurax.Page.t()
  def new_page!(browser) do
    case new_page(browser) do
      {:ok, page} -> page
      {:error, error} -> raise error
    end
  end

  @spec cookies(t()) :: Obscurax.CookieStore.t()
  def cookies(%__MODULE__{ref: ref}) do
    case Nif.browser_cookies(ref) do
      {:ok, store_ref} -> %Obscurax.CookieStore{ref: store_ref}
      {:error, error} -> raise error
    end
  end
end
