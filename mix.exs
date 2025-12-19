defmodule EctoAnnotate.MixProject do
  use Mix.Project

  @version "0.1.0"
  @source_url "https://github.com/yourusername/ecto_annotate"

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
      {:ecto_sql, "~> 3.0", optional: true}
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
      maintainers: ["Your Name"],
      licenses: ["MIT"],
      links: %{"GitHub" => @source_url}
    ]
  end
end
