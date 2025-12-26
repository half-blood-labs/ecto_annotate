defmodule EctoAnnotate.FormatterTest do
  use ExUnit.Case, async: true

  alias EctoAnnotate.Formatter

  describe "header/1" do
    test "returns colored header text" do
      result = Formatter.header("Test Header")
      assert is_binary(result)
      assert String.contains?(result, "Test Header")
    end
  end

  describe "print_table_info/3" do
    test "formats table information correctly" do
      table = :users

      schema = %{
        module: TestApp.User,
        table: :users,
        fields: [
          %{name: :email, type: :string, opts: %{}},
          %{name: :name, type: :string, opts: %{}}
        ],
        associations: %{
          belongs_to: [],
          has_many: [%{name: :posts, module: TestApp.Post}],
          has_one: [],
          many_to_many: []
        }
      }

      migration_info = %{
        columns: [
          %{name: :email, type: :string, opts: %{null: false}},
          %{name: :name, type: :string, opts: %{}}
        ]
      }

      # Capture IO output
      assert capture_io(fn ->
               Formatter.print_table_info(table, schema, migration_info)
             end) =~ "Table: users"

      assert capture_io(fn ->
               Formatter.print_table_info(table, schema, migration_info)
             end) =~ "Module:"
    end
  end

  defp capture_io(fun) do
    ExUnit.CaptureIO.capture_io(fun)
  end
end
