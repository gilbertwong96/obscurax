defmodule Obscurax.CallbackTest do
  use ExUnit.Case, async: true

  alias Obscurax.Nif

  # No scripts and no subresources: a page that asks for nothing the test did
  # not ask for itself, so interception only ever sees the requests under test.
  @fixture_html "<!doctype html><title>Intercepted</title><p>fixture</p>"

  setup do
    {:ok, browser} = Nif.browser_new(%{})
    {:ok, page} = Nif.browser_new_page(browser, self())
    on_exit(fn -> Nif.page_close(page) end)
    {:ok, page: page}
  end

  defp await_goto(page, url) do
    id = Nif.page_goto(page, url)
    await_result(id)
  end

  defp await_result(id) do
    receive do
      {:obscurax_result, ^id, :ok} -> :ok
      {:obscurax_result, ^id, :error, msg} -> flunk("goto failed: #{msg}")
    after
      30_000 -> flunk("goto timed out")
    end
  end

  # Answer the navigation's own document request with local markup, so a test
  # never depends on what a live site happens to serve. Anything the page would
  # have asked for on its own is gone with it; the intercepts left in the
  # mailbox are the ones the test's own fetch started.
  defp goto_fulfilling_document(page, url) do
    id = Nif.page_goto(page, url)

    receive do
      {:obscurax_intercept, ref, %{resource_type: "Document"}} ->
        :ok =
          Nif.reply_intercept(
            page,
            ref,
            {:fulfill, 200, %{"content-type" => "text/html"}, @fixture_html}
          )

        await_result(id)
    after
      30_000 -> flunk("goto timed out")
    end
  end

  test "on_request fires a message for page requests", %{page: page} do
    :ok = Nif.page_on_request(page, 1, self())

    await_goto(page, "https://example.com")

    assert_receive {:obscurax_request, 1, %{url: url, method: "GET"}}, 5_000
    assert url =~ "example.com"
  end

  test "enable_interception intercepts JS fetch and reply_intercept resolves it",
       %{page: page} do
    :ok = Nif.page_enable_interception(page, self())

    :ok = goto_fulfilling_document(page, "https://example.com")

    {:ok, _} =
      Nif.page_evaluate(page, "fetch('/').then(r => r.status).catch(e => 'err:' + e)")

    assert_receive {:obscurax_intercept, ref, %{url: url}}, 5_000
    assert url =~ "example.com"

    :ok = Nif.reply_intercept(page, ref, :continue)
  end

  test "enable_interception reports the request headers the page set", %{page: page} do
    :ok = Nif.page_enable_interception(page, self())

    :ok = goto_fulfilling_document(page, "https://example.com")

    {:ok, _} =
      Nif.page_evaluate(
        page,
        "fetch('/headers', {headers: {'x-test': 'yes'}}).catch(() => {})"
      )

    assert_receive {:obscurax_intercept, ref, %{headers: headers}}, 10_000
    assert headers["x-test"] == "yes"

    :ok = Nif.reply_intercept(page, ref, {:fulfill, 200, %{}, "ok"})
  end

  test "reply_intercept {:fulfill, ...} delivers the mocked status and body",
       %{page: page} do
    :ok = Nif.page_enable_interception(page, self())

    :ok = goto_fulfilling_document(page, "https://example.com")

    {:ok, _} =
      Nif.page_evaluate(
        page,
        "globalThis.__p = fetch('/mocked')" <>
          ".then(r => r.text().then(t => { globalThis.__r = r.status + ':' + t }))"
      )

    assert_receive {:obscurax_intercept, ref, %{url: url}}, 5_000
    assert url =~ "mocked"

    :ok = Nif.reply_intercept(page, ref, {:fulfill, 200, %{}, "mocked-body"})

    :ok = Nif.page_settle(page, 2_000)
    assert {:ok, "200:mocked-body"} = Nif.page_evaluate(page, "globalThis.__r")
  end

  test "on_response fires a message for page responses", %{page: page} do
    :ok = Nif.page_on_response(page, 1, self())

    await_goto(page, "https://example.com")

    assert_receive {:obscurax_response, 1, %{url: url, status: status}}, 5_000
    assert url =~ "example.com"
    assert is_integer(status)
  end
end
