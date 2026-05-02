defmodule LiveState do
  @moduledoc false

  alias Phoenix.Socket

  @doc """
  Adds the given paths to the list of frozen paths on the socket. Frozen paths
  are excluded from state diffs, allowing parts of state that won't change to
  skip both encoding and diffing on subsequent updates.

  Each path is anything accepted by `Kernel.update_in/3` — bare keys,
  `Access.at/1`, `Access.all/0`, custom 3-arity functions, etc.

  ## Examples

      socket = LiveState.add_frozen_paths(socket, [[:messages, Access.at(0)]])
  """
  def add_frozen_paths(%Socket{assigns: assigns} = socket, paths) when is_list(paths) do
    current = Map.get(assigns, :_frozen_paths, [])

    socket
    |> Socket.assign(:_frozen_paths, current ++ paths)
    |> Socket.assign(:_encoded_state_cache, nil)
  end

  @doc """
  Replaces the list of frozen paths on the socket with the given paths. Use
  `add_frozen_paths/2` instead if you want to append to the existing list.
  """
  def set_frozen_paths(%Socket{} = socket, paths) when is_list(paths) do
    socket
    |> Socket.assign(:_frozen_paths, paths)
    |> Socket.assign(:_encoded_state_cache, nil)
  end
end
