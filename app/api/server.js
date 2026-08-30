import express from "express";
import cors from "cors";
import ProductModel from "./models/productModel.js";
import productRoutes from "./routes/productRoutes.js";

const app = express();
app.use(cors());
app.use(express.json());

app.use("/", productRoutes);
app.use("/api", productRoutes);

async function initDb() {
  const maxRetries = 5;
  for (let attempt = 1; attempt <= maxRetries; attempt++) {
    try {
      await ProductModel.createTable();
      console.log("[✓] Database initialised — products table ready.");
      return;
    } catch (err) {
      console.error(
        `[!] DB connection attempt ${attempt}/${maxRetries} failed:`,
        err.message
      );
      if (attempt < maxRetries) {
        await new Promise((r) => setTimeout(r, 2000));
      }
    }
  }
  console.warn("[✗] Could not connect to DB after retries — /health still works.");
}

const PORT = process.env.PORT || 5000;

initDb().then(() => {
  app.listen(PORT, "0.0.0.0", () => {
    console.log(`[✓] NimbusCart API listening on port ${PORT}`);
  });
});
