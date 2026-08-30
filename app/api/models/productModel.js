import pool from "../config/db.js";

const ProductModel = {
  async createTable() {
    await pool.query(`
      CREATE TABLE IF NOT EXISTS products (
        id INT AUTO_INCREMENT PRIMARY KEY,
        name VARCHAR(255) NOT NULL,
        price DECIMAL(10, 2) NOT NULL,
        stock INT NOT NULL
      );
    `);
  },

  async findAll() {
    const [rows] = await pool.query(
      "SELECT id, name, price, stock FROM products ORDER BY id"
    );
    return rows.map((r) => ({
      id: r.id,
      name: r.name,
      price: parseFloat(r.price),
      stock: r.stock,
    }));
  },

  async create(name, price, stock) {
    const [result] = await pool.query(
      "INSERT INTO products (name, price, stock) VALUES (?, ?, ?)",
      [name, price, stock]
    );
    const [rows] = await pool.query(
      "SELECT id, name, price, stock FROM products WHERE id = ?",
      [result.insertId]
    );
    return {
      id: rows[0].id,
      name: rows[0].name,
      price: parseFloat(rows[0].price),
      stock: rows[0].stock,
    };
  },
};

export default ProductModel;
