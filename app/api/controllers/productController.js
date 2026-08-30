import ProductModel from "../models/productModel.js";

const ProductController = {
  health(_req, res) {
    res.json({ status: "ok" });
  },

  async getItems(_req, res) {
    try {
      const items = await ProductModel.findAll();
      res.json(items);
    } catch (err) {
      console.error("GET /items error:", err.message);
      res.status(500).json({ error: err.message });
    }
  },

  async createItem(req, res) {
    const { name, price, stock } = req.body;

    const missing = [];
    if (name === undefined || name === "") missing.push("name");
    if (price === undefined) missing.push("price");
    if (stock === undefined) missing.push("stock");

    if (missing.length > 0) {
      return res
        .status(400)
        .json({ error: `Missing fields: ${missing.join(", ")}` });
    }

    try {
      const item = await ProductModel.create(name, price, stock);
      res.status(201).json(item);
    } catch (err) {
      console.error("POST /items error:", err.message);
      res.status(500).json({ error: err.message });
    }
  },
};

export default ProductController;
