defmodule LiveState.Test.FrozenChannel do
  @moduledoc false

  use LiveState.Channel, web_module: LiveState.Test.Web

  @impl true
  def init(_channel, _payload, socket) do
    initial = Map.fetch!(socket.assigns, :test_initial_state)
    paths = Map.fetch!(socket.assigns, :test_frozen_paths)

    Phoenix.PubSub.subscribe(LiveState.Test.PubSub, "frozen")

    {:ok, initial, LiveState.add_frozen_paths(socket, paths)}
  end

  @impl true
  def handle_message({:set_state, new_state}, _state, socket) do
    {:noreply, new_state, socket}
  end

  def handle_message({:freeze, new_paths}, state, socket) do
    {:noreply, state, LiveState.add_frozen_paths(socket, new_paths)}
  end
end
