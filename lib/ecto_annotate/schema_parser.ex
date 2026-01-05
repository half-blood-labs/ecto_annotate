defmodule EctoAnnotate.SchemaParser do
  @moduledoc """
  Parses Ecto schema files to extract associations and relationships.
  """

  def parse(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        if schema_file?(content) do
          parse_schema(content, file_path)
        else
          nil
        end

      {:error, _} ->
        nil
    end
  end

  defp schema_file?(content) do
    # Must have both use Ecto.Schema and a schema declaration
    String.contains?(content, "use Ecto.Schema") and
      Regex.match?(~r/schema\s+["']/, content)
  end

  defp parse_schema(content, file_path) do
    module_name = extract_module_name(content, file_path)
    table = extract_table_name(content)
    fields = extract_fields(content)
    associations = extract_associations(content)
    timestamps = has_timestamps?(content)
    primary_key_type = detect_primary_key_type(content)

    %{
      module: module_name,
      table: table,
      fields: fields,
      associations: enrich_associations_with_id_type(associations, primary_key_type),
      timestamps: timestamps,
      primary_key_type: primary_key_type,
      file: file_path
    }
  end

  defp detect_primary_key_type(content) do
    # Check if schema uses @primary_key or @foreign_key_type with binary_id
    cond do
      Regex.match?(~r/@primary_key\s*\{.*type:\s*:binary_id,?/, content) ->
        :binary_id

      Regex.match?(~r/@primary_key\s*\{.*type:\s*Ecto\.UUID,?/, content) ->
        :binary_id

      Regex.match?(~r/@foreign_key_type\s*:binary_id/, content) ->
        :binary_id

      String.contains?(content, "@primary_key false") ->
        nil

      String.contains?(content, "binary_id: true") ->
        :binary_id

      true ->
        # Default is integer id
        :id
    end
  end

  defp enrich_associations_with_id_type(associations, primary_key_type) do
    # Add id_type to each association
    %{
      belongs_to:
        Enum.map(associations.belongs_to, fn assoc ->
          Map.put(assoc, :id_type, primary_key_type)
        end),
      has_many:
        Enum.map(associations.has_many, fn assoc ->
          Map.put(assoc, :id_type, primary_key_type)
        end),
      has_one:
        Enum.map(associations.has_one, fn assoc ->
          Map.put(assoc, :id_type, primary_key_type)
        end),
      many_to_many:
        Enum.map(associations.many_to_many, fn assoc ->
          Map.put(assoc, :id_type, primary_key_type)
        end)
    }
  end

  defp extract_module_name(content, file_path) do
    # Try to extract from defmodule
    case Regex.run(~r/defmodule\s+([\w\.]+)/, content) do
      [_, module] ->
        String.split(module, ".") |> Enum.map(&String.to_atom/1) |> Module.concat()

      _ ->
        # Fallback: derive from file path
        file_path
        |> Path.basename(".ex")
        |> String.split("/")
        |> Enum.take(-1)
        |> List.first()
        |> String.split("_")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join()
        |> String.to_atom()
    end
  end

  defp extract_table_name(content) do
    # Match schema "table_name" do
    case Regex.run(~r/schema\s+["'](\w+)["']/, content) do
      [_, table] ->
        String.to_atom(table)

      _ ->
        nil
    end
  end

  defp extract_fields(content) do
    # Extract field definitions
    # Handle both field :name, :type and field(:name, :type)
    field_pattern = ~r/field\s*(?:\(|:)(\w+)\s*,\s*(:?\w+)(?:\s*,\s*([^,\n)]+))?/i

    Regex.scan(field_pattern, content)
    |> Enum.map(fn match ->
      case match do
        [_, name, type, opts] when opts != nil ->
          %{
            name: String.to_atom(name),
            type: parse_type(type),
            opts: parse_field_opts(String.trim(opts))
          }

        [_, name, type] ->
          %{
            name: String.to_atom(name),
            type: parse_type(type),
            opts: parse_field_opts("")
          }
      end
    end)
  end

  defp parse_type(type_string) do
    type_string
    |> String.trim()
    |> String.replace(":", "")
    |> String.to_atom()
  end

  defp parse_field_opts(opts_string) do
    # Parse field options
    opts_string
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&String.contains?(&1, ":"))
    |> Enum.map(fn opt ->
      case String.split(opt, ":") do
        [key, value] ->
          {String.trim(key) |> String.to_atom(), String.trim(value)}

        _ ->
          nil
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.into(%{})
  end

  defp extract_associations(content) do
    belongs_to = extract_belongs_to(content)
    has_many = extract_has_many(content)
    has_one = extract_has_one(content)
    many_to_many = extract_many_to_many(content)

    %{
      belongs_to: belongs_to,
      has_many: has_many,
      has_one: has_one,
      many_to_many: many_to_many
    }
  end

  defp extract_belongs_to(content) do
    # Handle both belongs_to :name, Module and belongs_to(:name, Module)
    patterns = [
      ~r/belongs_to\(:(\w+),\s*([\w\.]+)\)/,
      ~r/belongs_to\s+:(\w+)\s*,\s*([\w\.]+)/
    ]

    patterns
    |> Enum.flat_map(&Regex.scan(&1, content))
    |> Enum.map(fn [_, name, module] ->
      %{
        name: String.to_atom(name),
        module: parse_module(module)
      }
    end)
    |> Enum.uniq_by(& &1.name)
  end

  defp extract_has_many(content) do
    # Handle both has_many :name, Module and has_many(:name, Module)
    patterns = [
      ~r/has_many\(:(\w+),\s*([\w\.]+)\)/,
      ~r/has_many\s+:(\w+)\s*,\s*([\w\.]+)/
    ]

    patterns
    |> Enum.flat_map(&Regex.scan(&1, content))
    |> Enum.map(fn [_, name, module] ->
      %{
        name: String.to_atom(name),
        module: parse_module(module)
      }
    end)
    |> Enum.uniq_by(& &1.name)
  end

  defp extract_has_one(content) do
    # Handle both has_one :name, Module and has_one(:name, Module)
    patterns = [
      ~r/has_one\(:(\w+),\s*([\w\.]+)\)/,
      ~r/has_one\s+:(\w+)\s*,\s*([\w\.]+)/
    ]

    patterns
    |> Enum.flat_map(&Regex.scan(&1, content))
    |> Enum.map(fn [_, name, module] ->
      %{
        name: String.to_atom(name),
        module: parse_module(module)
      }
    end)
    |> Enum.uniq_by(& &1.name)
  end

  defp extract_many_to_many(content) do
    # Handle both many_to_many :name, Module and many_to_many(:name, Module)
    pattern = ~r/many_to_many\s*(?:\(|:)(\w+)\s*,\s*([\w\.]+?)(?:\)|$)/i

    Regex.scan(pattern, content)
    |> Enum.map(fn [_, name, module] ->
      %{
        name: String.to_atom(name),
        module: parse_module(module)
      }
    end)
  end

  defp parse_module(module_string) do
    module_string
    |> String.split(".")
    |> Enum.map(&String.to_atom/1)
    |> Module.concat()
  end

  defp has_timestamps?(content) do
    String.contains?(content, "timestamps()")
  end
end
