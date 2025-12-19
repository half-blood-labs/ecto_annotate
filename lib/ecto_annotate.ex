defmodule EctoAnnotate do
  @moduledoc """
  EctoAnnotate - A Mix task to annotate your Ecto schemas with database information.

  Run `mix ecto_annotate` in your project to see database columns, relationships,
  and associations for all your schemas.
  """

  @doc """
  Main entry point for the annotation process.
  """
  def annotate(opts \\ []) do
    EctoAnnotate.Scanner.scan(opts)
  end
end
