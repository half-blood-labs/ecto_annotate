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
      primary_key = extract_primary_key(content, table)
      foreign_keys = extract_foreign_keys(content, table)

      {table,
       %{
         columns: columns,
         indexes: extract_indexes(content, table),
         primary_key: primary_key,
         foreign_keys: foreign_keys
       }}
    end)
    |> Enum.into(%{})
  end

  defp extract_tables(content) do
    # Match create table(:table_name) or table("table_name") or table('table_name')
    create_pattern = ~r/create\s+table\s*\((?::(\w+)|"(\w+)"|'(\w+)')\)/i
    # Match alter table(:table_name) do ... end
    alter_pattern = ~r/alter\s+table\s*\((?::(\w+)|"(\w+)"|'(\w+)')\)/i

    create_tables =
      Regex.scan(create_pattern, content)
      |> Enum.map(fn match ->
        # The regex captures different groups based on quote style
        # match[1] = atom, match[2] = double quote, match[3] = single quote
        table =
          cond do
            # atom :table_name
            Enum.at(match, 1) -> Enum.at(match, 1)
            # string "table_name"
            Enum.at(match, 2) -> Enum.at(match, 2)
            # string 'table_name'
            Enum.at(match, 3) -> Enum.at(match, 3)
            true -> nil
          end

        if table, do: String.to_atom(table), else: nil
      end)
      |> Enum.filter(& &1)

    alter_tables =
      Regex.scan(alter_pattern, content)
      |> Enum.map(fn match ->
        table =
          cond do
            Enum.at(match, 1) -> Enum.at(match, 1)
            Enum.at(match, 2) -> Enum.at(match, 2)
            Enum.at(match, 3) -> Enum.at(match, 3)
            true -> nil
          end

        if table, do: String.to_atom(table), else: nil
      end)
      |> Enum.filter(& &1)

    (create_tables ++ alter_tables)
    |> Enum.uniq()
  end

  defp extract_columns(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)
    # Find the create table(:table_name) do ... end block
    # Match table(:table_name), table("table_name"), or table('table_name')
    table_pattern =
      ~r/create\s+table\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')\s*\)\s+do\s+(.*?)\s+end/si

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
    # Handle both simple types like :string and function calls like references(...)
    # Split by lines and process each add statement
    block
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.starts_with?(&1, "add"))
    |> Enum.map(fn line ->
      # Match: add :column_name, type_expression, options
      # Type expression can be :string, references(...), etc.
      case Regex.run(~r/add\s+:(\w+)\s*,\s*([^,]+?)(?:,\s*(.+))?$/, line) do
        [_, name, type_expr, opts] when opts != nil ->
          %{
            name: String.to_atom(name),
            type: parse_type_expression(String.trim(type_expr)),
            opts: parse_opts(String.trim(opts))
          }

        [_, name, type_expr] ->
          # Check if options are embedded in the type expression
          trimmed = String.trim(type_expr)
          # Look for comma followed by keyword options after the type
          case Regex.run(~r/^([^,]+?),\s*(.+)$/, trimmed) do
            [_, type_part, opts_part] ->
              %{
                name: String.to_atom(name),
                type: parse_type_expression(String.trim(type_part)),
                opts: parse_opts(String.trim(opts_part))
              }

            _ ->
              %{
                name: String.to_atom(name),
                type: parse_type_expression(trimmed),
                opts: %{}
              }
          end

        _ ->
          nil
      end
    end)
    |> Enum.filter(& &1)
  end

  defp parse_type_expression(expr) do
    expr = String.trim(expr)
    # Handle function calls like references(:users, ...)
    if String.starts_with?(expr, "references(") do
      :references
    else
      # Handle simple types like :string, string, etc.
      expr
      |> String.replace(":", "")
      |> String.trim()
      |> String.to_atom()
    end
  end

  defp extract_add_columns(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)
    # Find add statements within alter table(:table_name) blocks
    # Match table(:table_name), table("table_name"), or table('table_name')
    alter_pattern =
      ~r/alter\s+table\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')\s*\)\s+do\s+(.*?)\s+end/si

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

    # Match create unique_index(:table_name, [:column1, :column2])
    unique_index_pattern =
      ~r/create\s+unique_index\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')\s*,\s*\[(.*?)\]\)/i

    # Match create index(:table_name, [:column1, :column2])
    regular_index_pattern =
      ~r/create\s+index\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')\s*,\s*\[(.*?)\]\)/i

    unique_indexes =
      Regex.scan(unique_index_pattern, content)
      |> Enum.map(fn [_, columns] ->
        columns_list = parse_index_columns(columns)

        %{
          columns: columns_list,
          unique: true,
          name:
            "index_#{table_name}_on_#{Enum.join(Enum.map(columns_list, &Atom.to_string/1), "_and_")}"
        }
      end)

    regular_indexes =
      Regex.scan(regular_index_pattern, content)
      |> Enum.map(fn [_, columns] ->
        columns_list = parse_index_columns(columns)

        %{
          columns: columns_list,
          unique: false,
          name:
            "index_#{table_name}_on_#{Enum.join(Enum.map(columns_list, &Atom.to_string/1), "_and_")}"
        }
      end)

    (unique_indexes ++ regular_indexes)
    |> Enum.uniq_by(& &1.name)
  end

  defp parse_index_columns(columns_string) do
    columns_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.map(&String.replace(&1, ":", ""))
    |> Enum.map(&String.replace(&1, ~r/["']/, ""))
    |> Enum.map(&String.to_atom/1)
  end

  defp extract_primary_key(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)

    # Match create table(:table_name, primary_key: false)
    # Match create table(:table_name) # defaults to :id
    # Match create table(:table_name, primary_key: :uuid)

    table_pattern =
      ~r/create\s+table\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')(?:,\s*([^\)]+))?\)/i

    case Regex.run(table_pattern, content) do
      [_, opts] when opts != nil ->
        # Parse options
        if String.contains?(opts, "primary_key: false") do
          nil
        else
          case Regex.run(~r/primary_key:\s*:(\w+)/, opts) do
            [_, pk_type] -> String.to_atom(pk_type)
            # Default
            _ -> :id
          end
        end

      _ ->
        # Check if table uses binary_id
        if String.contains?(content, "table :#{table_name}, primary_key: false") do
          nil
        else
          # Check for binary_id in schema or migration
          if String.contains?(content, "binary_id") or String.contains?(content, "Ecto.UUID") do
            :binary_id
          else
            # Default primary key
            :id
          end
        end
    end
  end

  defp extract_foreign_keys(content, table) do
    # Convert atom to string for regex matching
    table_name = Atom.to_string(table)

    # Match references(:table, on_delete: :delete_all, on_update: :restrict)
    # This is extracted from columns, but we'll parse it separately here
    table_pattern =
      ~r/create\s+table\s*\((?::#{table_name}|"#{table_name}"|'#{table_name}')\s*\)\s+do\s+(.*?)\s+end/si

    case Regex.run(table_pattern, content) do
      [_, block] ->
        # Find all add statements with references
        references_pattern =
          ~r/add\s+:(\w+)\s*,\s*references\s*\((?::(\w+)|"(\w+)"|'(\w+)')(?:,\s*([^\)]+))?\)/i

        Regex.scan(references_pattern, block)
        |> Enum.map(fn match ->
          [_, column_name, ref_atom, ref_double, ref_single, opts_string] = match

          # Extract referenced table (one of the groups will be non-nil)
          ref_table = ref_atom || ref_double || ref_single

          # Extract options (on_delete, on_update)
          opts = if opts_string, do: parse_reference_opts(opts_string), else: %{}

          %{
            column: String.to_atom(column_name),
            references_table: if(ref_table, do: String.to_atom(ref_table), else: nil),
            on_delete: Map.get(opts, :on_delete),
            on_update: Map.get(opts, :on_update)
          }
        end)

      _ ->
        []
    end
  end

  defp parse_reference_opts(opts_string) when opts_string == "" or opts_string == nil, do: %{}

  defp parse_reference_opts(opts_string) do
    opts_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.contains?(&1, ":"))
    |> Enum.map(fn opt ->
      # Match on_delete: :delete_all or on_delete: :restrict
      case Regex.run(~r/(\w+):\s*:(\w+)/, opt) do
        [_, key, value] ->
          {String.to_atom(key), String.to_atom(value)}

        _ ->
          # Try without colon prefix
          case Regex.run(~r/(\w+):\s*(\w+)/, opt) do
            [_, key, value] ->
              {String.to_atom(key), String.to_atom(value)}

            _ ->
              nil
          end
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.into(%{})
  end
end
