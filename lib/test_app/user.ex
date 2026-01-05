defmodule TestApp.User do
  use Ecto.Schema

  # == Schema Information
  #
  # Table name: users
  #
  # Primary Key: integer id
  #
  # Columns:
  #   age : integer
  #   balance : decimal [default: "0.0", precision: 10, scale: 2]
  #   bio : text
  #   email : string [null: :false]
  #   is_active : boolean [default: :true]
  #   name : string

  # Indexes:
  #   index_users_on_email: [email] (unique)

  # Associations:
  #   has_one :profile -> TestApp.Profile (integer id)
  #   has_many :posts -> TestApp.Post (integer id)

  schema "users" do
    field(:email, :string)
    field(:name, :string)
    field(:age, :integer)
    field(:is_active, :boolean, default: true)
    field(:bio, :string)
    field(:balance, :decimal)

    has_many(:posts, TestApp.Post)
    has_one(:profile, TestApp.Profile)

    timestamps()
  end
end
