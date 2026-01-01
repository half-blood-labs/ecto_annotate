defmodule EctoAnnotate.Config do
  @moduledoc """
  Handles configuration for EctoAnnotate.
  Supports configuration via .ecto_annotate.exs file or environment variables.
  """

  @default_config %{
    migrations_path: "priv/repo/migrations",
    schemas_path: "lib",
    exclude: ["ecto_annotate"],
    position: :before,
    show_indexes: true,
    show_foreign_keys: true,
    show_primary_keys: true
  }

  def load(opts \\ []) do
    project_root = File.cwd!()
    config_file = Path.join(project_root, ".ecto_annotate.exs")

    file_config =
      if File.exists?(config_file) do
        load_config_file(config_file)
      else
        %{}
      end

    # Convert opts from keyword list to map if needed
    opts_map = 
      case opts do
        list when is_list(list) -> Enum.into(list, %{})
        map when is_map(map) -> map
        _ -> %{}
      end

    # Merge: defaults < file config < command line opts
    @default_config
    |> Map.merge(file_config)
    |> Map.merge(opts_map)
  end

  defp load_config_file(path) do
    case File.read(path) do
      {:ok, content} ->
        try do
          {config, _} = Code.eval_string(content)
          if is_map(config), do: config, else: %{}
        rescue
          _ -> %{}
        end

      {:error, _} ->
        %{}
    end
  end
end
