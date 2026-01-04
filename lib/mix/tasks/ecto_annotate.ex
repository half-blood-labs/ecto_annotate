defmodule Mix.Tasks.EctoAnnotate do
  @moduledoc """
  Mix task to annotate Ecto schemas with database information.

  ## Examples

      mix ecto_annotate
      mix ecto_annotate --format json
      mix ecto_annotate --annotate
      mix ecto_annotate --annotate --position top
      mix ecto_annotate --remove

  ## Options

    * `--format` - Output format (default: table, options: table, json)
    * `--annotate` - Add/update annotations in schema files
    * `--remove` - Remove annotations from schema files
    * `--position` - Position for annotations (default: before, options: top, before)
    * `--migrations-path` - Custom path for migrations (default: priv/repo/migrations)
    * `--schemas-path` - Custom path for schemas (default: lib)
  """
  use Mix.Task

  @shortdoc "Annotate Ecto schemas with database columns and associations"

  alias EctoAnnotate.{Scanner, AnnotationWriter, Config}

  @switches [
    format: :string,
    annotate: :boolean,
    remove: :boolean,
    position: :string,
    migrations_path: :string,
    schemas_path: :string
  ]

  @aliases [
    f: :format,
    a: :annotate,
    r: :remove,
    p: :position
  ]

  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    # Convert opts to map format for Config
    opts_map = 
      opts
      |> Enum.map(fn 
        {:format, "json"} -> {:format, :json}
        {:format, val} -> {:format, val}
        {:position, "top"} -> {:position, :top}
        {:position, "before"} -> {:position, :before}
        {:position, val} -> {:position, String.to_atom(val)}
        {:annotate, true} -> {:annotate, true}
        {:remove, true} -> {:remove, true}
        other -> other
      end)
      |> Enum.into(%{})

    config = Config.load(opts_map)

    cond do
      opts_map[:annotate] ->
        annotate_files(config)

      opts_map[:remove] ->
        remove_annotations(config)

      true ->
        # Just display output
        EctoAnnotate.annotate(Keyword.new(opts_map))
    end
  end

  defp annotate_files(config) do
    project_root = File.cwd!()
    
    # Scan migrations
    migrations = Scanner.scan_migrations(project_root, config)
    
    # Scan schemas
    schemas = Scanner.scan_schemas(project_root, config)
    
    # Get position from config
    position = Map.get(config, :position, :before)
    
    IO.puts("Annotating schema files...")
    
    results =
      schemas
      |> Enum.map(fn schema ->
        case AnnotationWriter.annotate_file(schema.file, migrations, position) do
          {:ok, path} ->
            IO.puts("  ✓ #{Path.relative_to(path, project_root)}")
            :ok

          {:error, reason} ->
            IO.puts("  ✗ #{Path.relative_to(schema.file, project_root)}: #{inspect(reason)}")
            :error
        end
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    total_count = length(results)
    
    IO.puts("")
    IO.puts("Annotated #{success_count}/#{total_count} schema files.")
  end

  defp remove_annotations(config) do
    project_root = File.cwd!()
    schemas = Scanner.scan_schemas(project_root, config)
    
    IO.puts("Removing annotations from schema files...")
    
    results =
      schemas
      |> Enum.map(fn schema ->
        case AnnotationWriter.remove_annotations(schema.file) do
          {:ok, path} ->
            IO.puts("  ✓ #{Path.relative_to(path, project_root)}")
            :ok

          {:error, reason} ->
            IO.puts("  ✗ #{Path.relative_to(schema.file, project_root)}: #{inspect(reason)}")
            :error
        end
      end)

    success_count = Enum.count(results, &(&1 == :ok))
    total_count = length(results)
    
    IO.puts("")
    IO.puts("Removed annotations from #{success_count}/#{total_count} schema files.")
  end
end
