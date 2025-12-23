defmodule EctoAnnotate.SchemaParserTest do
  use ExUnit.Case, async: true

  alias EctoAnnotate.SchemaParser

  describe "parse/1" do
    test "parses a simple schema file" do
      schema_content = """
      defmodule TestApp.User do
        use Ecto.Schema

        schema "users" do
          field :email, :string
          field :name, :string
          field :age, :integer

          timestamps()
        end
      end
      """

      file_path = create_temp_file(schema_content)
      result = SchemaParser.parse(file_path)

      assert result.module == TestApp.User
      assert result.table == :users
      assert length(result.fields) == 3
      assert Enum.any?(result.fields, &(&1.name == :email))
      assert result.timestamps == true

      cleanup_temp_file(file_path)
    end

    test "parses schema with associations" do
      schema_content = """
      defmodule TestApp.User do
        use Ecto.Schema

        schema "users" do
          field :email, :string

          has_many :posts, TestApp.Post
          has_one :profile, TestApp.Profile
          belongs_to :company, TestApp.Company
        end
      end
      """

      file_path = create_temp_file(schema_content)
      result = SchemaParser.parse(file_path)

      assert result.module == TestApp.User
      assert length(result.associations.has_many) == 1
      assert length(result.associations.has_one) == 1
      assert length(result.associations.belongs_to) == 1

      assert List.first(result.associations.has_many).name == :posts
      assert List.first(result.associations.has_many).module == TestApp.Post

      cleanup_temp_file(file_path)
    end

    test "returns nil for non-schema file" do
      non_schema_content = """
      defmodule TestApp.SomeModule do
        def some_function do
          :ok
        end
      end
      """

      file_path = create_temp_file(non_schema_content)
      result = SchemaParser.parse(file_path)
      assert result == nil

      cleanup_temp_file(file_path)
    end

    test "returns nil for non-existent file" do
      result = SchemaParser.parse("/nonexistent/path.ex")
      assert result == nil
    end

    test "parses schema with field options" do
      schema_content = """
      defmodule TestApp.User do
        use Ecto.Schema

        schema "users" do
          field :email, :string
          field :is_active, :boolean, default: true
        end
      end
      """

      file_path = create_temp_file(schema_content)
      result = SchemaParser.parse(file_path)

      assert length(result.fields) == 2
      email_field = Enum.find(result.fields, &(&1.name == :email))
      assert email_field.type == :string

      cleanup_temp_file(file_path)
    end
  end

  defp create_temp_file(content) do
    file_path = System.tmp_dir!() |> Path.join("test_schema_#{:rand.uniform(10000)}.ex")
    File.write!(file_path, content)
    file_path
  end

  defp cleanup_temp_file(file_path) do
    File.rm(file_path)
  end
end
