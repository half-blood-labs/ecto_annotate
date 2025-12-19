defmodule Mix.Tasks.EctoAnnotate do
  @moduledoc """
  Mix task to annotate Ecto schemas with database information.

  ## Examples

      mix ecto_annotate
      mix ecto_annotate --format json

  ## Options

    * `--format` - Output format (default: table, options: table, json)
  """
  use Mix.Task

  @shortdoc "Annotate Ecto schemas with database columns and associations"

  @switches [
    format: :string
  ]

  @aliases [
    f: :format
  ]

  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    format =
      case opts[:format] do
        "json" -> :json
        _ -> :table
      end

    EctoAnnotate.annotate(format: format)
  end
end
