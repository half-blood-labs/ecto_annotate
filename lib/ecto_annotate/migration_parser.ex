defmodule EctoAnnotate.MigrationParser do
  @moduledoc """
  Parses Ecto migration files to extract table and column information.
  """

  def parse(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        parse_content(content)

      {:error, _} ->
        nil
    end
  end

  defp parse_content(content) do
    # Extract table name from create/alter statements
    tables = extract_tables(content)

    # Extract columns for each table
    tables
    |> Enum.map(fn table ->
      columns = extract_columns(content, table)
      {table, %{columns: columns, indexes: extract_indexes(content, table)}}
    end)
    |> Enum.into(%{})
  end

  defp extract_tables(content) do
    # Match create table(:table_name) do ... end
    create_pattern = ~r/create\s+table\s*\((?::|"|')(\w+)(?::|"|')\)/i
    # Match alter table(:table_name) do ... end
    alter_pattern = ~r/alter\s+table\s*\((?::|"|')(\w+)(?::|"|')\)/i

    create_tables =
      Regex.scan(create_pattern, content)
      |> Enum.map(fn [_, table] -> String.to_atom(table) end)

    alter_tables =
      Regex.scan(alter_pattern, content)
      |> Enum.map(fn [_, table] -> String.to_atom(table) end)

    (create_tables ++ alter_tables)
    |> Enum.uniq()
  end

  defp extract_columns(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)
    # Find the create table(:table_name) do ... end block
    table_pattern = ~r/create\s+table\s*\((?::|"|')#{table_name}(?::|"|')\)\s+do\s+(.*?)\s+end/si

    case Regex.run(table_pattern, content) do
      [_, block] ->
        parse_column_block(block)

      _ ->
        # Try to find add statements in alter table blocks
        extract_add_columns(content, table)
    end
  end

  defp parse_column_block(block) do
    # Match add :column_name, :type, options
    # This pattern handles multi-line definitions
    column_pattern = ~r/add\s+:(\w+)\s*,\s*(:?\w+)(?:[,\s]+([^\n]+))?/i

    Regex.scan(column_pattern, block)
    |> Enum.map(fn [_, name, type, opts] ->
      %{
        name: String.to_atom(name),
        type: parse_type(type),
        opts: parse_opts(opts || "")
      }
    end)
  end

  defp extract_add_columns(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)
    # Find add statements within alter table(:table_name) blocks
    alter_pattern = ~r/alter\s+table\s*\((?::|"|')#{table_name}(?::|"|')\)\s+do\s+(.*?)\s+end/si

    case Regex.run(alter_pattern, content) do
      [_, block] ->
        # Match add :column_name, :type, options
        add_pattern = ~r/add\s+:(\w+)\s*,\s*(:?\w+)(?:[,\s]+([^\n]+))?/i

        Regex.scan(add_pattern, block)
        |> Enum.map(fn [_, name, type, opts] ->
          %{
            name: String.to_atom(name),
            type: parse_type(type),
            opts: parse_opts(opts || "")
          }
        end)

      _ ->
        []
    end
  end

  defp parse_type(type_string) do
    type_string
    |> String.trim()
    |> String.replace(":", "")
    |> String.to_atom()
  end

  defp parse_opts(opts_string) do
    # Parse options like null: false, default: value, etc.
    opts_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.contains?(&1, ":"))
    |> Enum.map(fn opt ->
      case String.split(opt, ":") do
        [key, value] ->
          {String.trim(key) |> String.to_atom(), parse_value(String.trim(value))}

        _ ->
          nil
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.into(%{})
  end

  defp parse_value(value) do
    value
    |> String.trim()
    |> case do
      "true" ->
        true

      "false" ->
        false

      "nil" ->
        nil

      v ->
        cond do
          String.starts_with?(v, "\"") or String.starts_with?(v, "'") ->
            String.slice(v, 1..-2)

          String.match?(v, ~r/^\d+$/) ->
            String.to_integer(v)

          true ->
            v
        end
    end
  end

  defp extract_indexes(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)
    # Match create index(:table_name, [:column1, :column2])
    index_pattern = ~r/create\s+index\s*\((?::|"|')#{table_name}(?::|"|')\s*,\s*\[(.*?)\]\)/i

    Regex.scan(index_pattern, content)
    |> Enum.map(fn [_, columns] ->
      columns
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.map(&String.replace(&1, ":", ""))
      |> Enum.map(&String.replace(&1, ~r/["']/, ""))
      |> Enum.map(&String.to_atom/1)
    end)
  end
end
