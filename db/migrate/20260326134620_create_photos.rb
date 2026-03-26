class CreatePhotos < ActiveRecord::Migration[8.1]
  def change
    create_table :photos do |t|
      t.string :title
      t.decimal :latitude
      t.decimal :longitude
      t.text :image_data
      t.references :route, null: true, foreign_key: true

      t.timestamps
    end
  end
end
