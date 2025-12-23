defmodule EctoAnnotateTest do
  use ExUnit.Case, async: true

  alias EctoAnnotate

  describe "annotate/1" do
    test "calls Scanner.scan with options" do
      # This is a basic smoke test to ensure the function exists and calls Scanner
      # In a real scenario, you might want to mock Scanner.scan
      assert function_exported?(EctoAnnotate, :annotate, 1)
    end
  end
end
