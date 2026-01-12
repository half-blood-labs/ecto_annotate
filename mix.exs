defmodule EctoAnnotate.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/half-blood-labs/ecto_annotate"

  def project do
    [
      app: :ecto_annotate,
      version: @version,
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      description: description(),
      package: package(),
      name: "EctoAnnotate",
      source_url: @source_url
    ]
  end

  def application do
    [
      extra_applications: [:logger]
    ]
  end

  defp deps do
    [
      {:ecto, "~> 3.0", optional: true},
      {:ecto_sql, "~> 3.0", optional: true},
      {:ex_doc, ">= 0.0.0", only: :dev, runtime: false}
    ]
  end

  defp description do
    """
    A Mix task to annotate your Ecto schemas with database column information,
    relationships, and associations - inspired by Ruby's annotate gem.
    """
  end

  defp package do
    [
      maintainers: ["Junaid Farooq"],
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url}
    ]
  end
end
