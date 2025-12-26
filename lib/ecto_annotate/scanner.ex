defmodule EctoAnnotate.Scanner do
  @moduledoc """
  Scans migrations and schemas to extract database information.
  """

  alias EctoAnnotate.{MigrationParser, SchemaParser, Formatter}

  def scan(opts \\ []) do
    project_root = File.cwd!()

    IO.puts(Formatter.header("EctoAnnotate - Database Schema Analysis"))
    IO.puts("")

    # Scan migrations
    migrations = scan_migrations(project_root)

    # Scan schemas
    schemas = scan_schemas(project_root)

    # Combine and format output
    format_output(migrations, schemas, opts)
  end

  defp scan_migrations(project_root) do
    migrations_path = Path.join(project_root, "priv/repo/migrations")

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

  defp scan_schemas(project_root) do
    lib_path = Path.join(project_root, "lib")

    if File.exists?(lib_path) do
      lib_path
      |> find_schema_files()
      |> Enum.map(&SchemaParser.parse/1)
      |> Enum.filter(& &1)
      |> Enum.filter(&(&1.table != nil))
    else
      []
    end
  end

  defp find_schema_files(path) do
    path
    |> File.ls!()
    |> Enum.flat_map(fn item ->
      full_path = Path.join(path, item)

      # Skip the library's own directory by checking if the directory name is "ecto_annotate"
      if item == "ecto_annotate" and File.dir?(full_path) do
        []
      else
        if File.dir?(full_path) do
          find_schema_files(full_path)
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
      format_table(migrations, schemas)
    end
  end

  defp format_table(migrations, schemas) do
    # Group schemas by table name
    schemas_by_table =
      schemas
      |> Enum.group_by(& &1.table)

    # Display each table
    Enum.each(schemas_by_table, fn {table, schema_list} ->
      schema = List.first(schema_list)
      migration_info = Map.get(migrations, table, %{})

      Formatter.print_table_info(table, schema, migration_info)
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
