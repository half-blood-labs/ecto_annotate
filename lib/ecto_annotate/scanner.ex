defmodule EctoAnnotate.Scanner do
  @moduledoc """
  Scans migrations and schemas to extract database information.
  """

  alias EctoAnnotate.{MigrationParser, SchemaParser, Formatter, Config}

  def scan(opts \\ []) do
    project_root = File.cwd!()
    config = Config.load(opts)

    IO.puts(Formatter.header("EctoAnnotate - Database Schema Analysis"))
    IO.puts("")

    # Scan migrations
    migrations = scan_migrations(project_root, config)

    # Scan schemas
    schemas = scan_schemas(project_root, config)

    # Convert opts to map and merge with config
    opts_map =
      case opts do
        list when is_list(list) -> Enum.into(list, %{})
        map when is_map(map) -> map
        _ -> %{}
      end

    # Combine and format output
    format_output(migrations, schemas, Map.merge(config, opts_map))
  end

  # Make these functions public so they can be used by the mix task
  def scan_migrations(project_root, config) do
    migrations_path = Map.get(config, :migrations_path, "priv/repo/migrations")
    
    # Handle both relative and absolute paths
    migrations_path = 
      if String.starts_with?(migrations_path, "/") do
        migrations_path
      else
        Path.join(project_root, migrations_path)
      end

    if File.exists?(migrations_path) do
      migrations_path
      |> File.ls!()
      |> Enum.filter(&String.ends_with?(&1, ".exs"))
      |> Enum.map(fn file ->
        path = Path.join(migrations_path, file)
        MigrationParser.parse(path)
      end)
      |> Enum.filter(& &1)
      |> Enum.reduce(%{}, fn migration, acc ->
        Map.merge(acc, migration, fn _key, v1, v2 -> Map.merge(v1, v2) end)
      end)
    else
      %{}
    end
  end

  def scan_schemas(project_root, config) do
    schemas_path = Map.get(config, :schemas_path, "lib")
    
    # Handle both relative and absolute paths
    schemas_path = 
      if String.starts_with?(schemas_path, "/") do
        schemas_path
      else
        Path.join(project_root, schemas_path)
      end

    exclude = Map.get(config, :exclude, ["ecto_annotate"])

    if File.exists?(schemas_path) do
      schemas_path
      |> find_schema_files(exclude)
      |> Enum.map(&SchemaParser.parse/1)
      |> Enum.filter(& &1)
      |> Enum.filter(&(&1.table != nil))
    else
      []
    end
  end

  defp find_schema_files(path, exclude) do
    path
    |> File.ls!()
    |> Enum.flat_map(fn item ->
      full_path = Path.join(path, item)

      # Skip excluded directories - only check if the directory name itself matches
      # Don't check full path to avoid excluding legitimate subdirectories
      should_exclude = File.dir?(full_path) and Enum.member?(exclude, item)

      if should_exclude do
        []
      else
        if File.dir?(full_path) do
          find_schema_files(full_path, exclude)
        else
          if String.ends_with?(item, ".ex") do
            [full_path]
          else
            []
          end
        end
      end
    end)
  end

  defp format_output(migrations, schemas, opts) do
    if opts[:format] == :json do
      format_json(migrations, schemas)
    else
      format_table(migrations, schemas, opts)
    end
  end

  defp format_table(migrations, schemas, opts) do
    # Group schemas by table name
    schemas_by_table =
      schemas
      |> Enum.group_by(& &1.table)

    # Display each table
    Enum.each(schemas_by_table, fn {table, schema_list} ->
      schema = List.first(schema_list)
      migration_info = Map.get(migrations, table, %{})

      Formatter.print_table_info(table, schema, migration_info, opts)
    end)
  end

  defp format_json(migrations, schemas) do
    result = %{
      migrations: migrations,
      schemas: schemas
    }

    # Try to use Jason if available, otherwise use inspect
    if Code.ensure_loaded?(Jason) do
      encoded = apply(Jason, :encode!, [result, [pretty: true]])
      IO.puts(encoded)
    else
      IO.inspect(result, pretty: true, limit: :infinity)
    end
  end
end
