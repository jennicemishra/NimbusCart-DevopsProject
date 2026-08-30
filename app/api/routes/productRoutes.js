import express from "express";
const router = express.Router();
import ProductController from "../controllers/productController.js";

router.get("/health", ProductController.health);
router.get("/items", ProductController.getItems);
router.post("/items", ProductController.createItem);

export default router;
