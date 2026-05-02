defmodule LiveState.FrozenPathsTest do
  use ExUnit.Case

  import Phoenix.ChannelTest
  import LiveState.TestHelpers

  alias LiveState.Test.FrozenChannel
  alias LiveState.Test.UserSocket

  @endpoint LiveState.Test.Endpoint

  setup do
    start_supervised(@endpoint)
    start_supervised(Phoenix.PubSub.child_spec(name: LiveState.Test.PubSub))
    :ok
  end

  defp join_frozen(assigns) do
    {:ok, _, socket} =
      socket(UserSocket, "wut", assigns)
      |> subscribe_and_join(FrozenChannel, "frozen:all", %{})

    socket
  end

  defp set_state(new_state) do
    Phoenix.PubSub.broadcast(LiveState.Test.PubSub, "frozen", {:set_state, new_state})
  end

  test "paths listed in :_frozen_paths are excluded from diffs" do
    join_frozen(%{
      test_initial_state: %{settled: "original", live: "v1"},
      test_frozen_paths: [[:settled]]
    })

    assert_state_change(%{settled: "original", live: "v1"})

    set_state(%{settled: "MUTATED", live: "v2"})

    assert_state_patch([
      %{"op" => "replace", "path" => "/live", "value" => "v2"}
    ])
  end

  test "Access.at/1 freezes a specific list element by index" do
    join_frozen(%{
      test_initial_state: %{messages: [%{text: "first"}, %{text: "second"}]},
      test_frozen_paths: [[:messages, Access.at(0)]]
    })

    assert_state_change(%{messages: [%{text: "first"}, %{text: "second"}]})

    set_state(%{messages: [%{text: "MUTATED"}, %{text: "second updated"}]})

    assert_state_patch([
      %{"op" => "replace", "path" => "/messages/1/text", "value" => "second updated"}
    ])
  end

  test "a custom function works as a path segment" do
    freeze_all_but_last = fn :get_and_update, list, next when is_list(list) ->
      {init, [last]} = Enum.split(list, -1)
      {gets, updates} = init |> Enum.map(next) |> Enum.unzip()
      {gets, updates ++ [last]}
    end

    join_frozen(%{
      test_initial_state: %{
        messages: [%{text: "first"}, %{text: "second"}, %{text: "third"}]
      },
      test_frozen_paths: [[:messages, freeze_all_but_last]]
    })

    assert_state_change(%{
      messages: [%{text: "first"}, %{text: "second"}, %{text: "third"}]
    })

    set_state(%{
      messages: [%{text: "MUTATED1"}, %{text: "MUTATED2"}, %{text: "third updated"}]
    })

    assert_state_patch([
      %{"op" => "replace", "path" => "/messages/2/text", "value" => "third updated"}
    ])
  end

  test "frozen paths can be added at runtime via socket assigns" do
    join_frozen(%{
      test_initial_state: %{a: "v1", b: "v1"},
      test_frozen_paths: []
    })

    assert_state_change(%{a: "v1", b: "v1"})

    Phoenix.PubSub.broadcast(LiveState.Test.PubSub, "frozen", {:freeze, [[:b]]})

    set_state(%{a: "v2", b: "MUTATED but suppressed"})

    assert_state_patch([%{"op" => "replace", "path" => "/a", "value" => "v2"}])
  end

  test "lvs_refresh returns the full un-swapped state" do
    socket =
      join_frozen(%{
        test_initial_state: %{settled: "original", live: "v1"},
        test_frozen_paths: [[:settled]]
      })

    assert_state_change(%{settled: "original", live: "v1"})

    set_state(%{settled: "MUTATED", live: "v2"})
    assert_state_patch([%{"op" => "replace", "path" => "/live", "value" => "v2"}])

    push(socket, "lvs_refresh", %{})

    assert_state_change(%{settled: "MUTATED", live: "v2"})
  end

  test "multiple frozen paths are all excluded from diffs" do
    join_frozen(%{
      test_initial_state: %{
        user: %{name: "Alex"},
        settings: %{theme: "dark"},
        counter: 1
      },
      test_frozen_paths: [[:user], [:settings]]
    })

    assert_state_change(%{
      user: %{name: "Alex"},
      settings: %{theme: "dark"},
      counter: 1
    })

    set_state(%{
      user: %{name: "MUTATED"},
      settings: %{theme: "MUTATED"},
      counter: 2
    })

    assert_state_patch([
      %{"op" => "replace", "path" => "/counter", "value" => 2}
    ])
  end

  test "Access.all/0 freezes every element of a list" do
    join_frozen(%{
      test_initial_state: %{items: [%{v: 1}, %{v: 2}], other: "v1"},
      test_frozen_paths: [[:items, Access.all()]]
    })

    assert_state_change(%{items: [%{v: 1}, %{v: 2}], other: "v1"})

    set_state(%{items: [%{v: 100}, %{v: 200}], other: "v2"})

    assert_state_patch([
      %{"op" => "replace", "path" => "/other", "value" => "v2"}
    ])
  end
end
