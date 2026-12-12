# Seguimiento de Implementación: Producto Sellado & Catálogo Multi-TCG

Este documento registra el progreso atómico de cada fase y tarea técnica. Si la cuota de tokens se agota o la sesión se reinicia, este archivo indica con exactitud el estado del proyecto y el siguiente paso a ejecutar.

**Última Actualización:** 2026-11-25 01:22  
**Estado General:** Fases 1 a 6 100% COMPLETADAS. UI Oficial 3 Columnas totalmente funcional y conectada a API.  
**Siguiente Paso:** Verificación en producción / pruebas operativas.

---

## Fases y Tareas de Implementación

### Fase 1: Base de Datos (`optux-db`) - [x] COMPLETADA
- [x] **1.1. Migración Main `V7__create_multi_tcg_product_catalog.sql`**:
  - Tabla `ursas_vault.tcg_games` (`tcg_game_id`, `code`, `name`, `publisher`, `is_active`).
  - Semillas de juegos: MTG, POKEMON, LORCANA, ONE_PIECE, UNIVERSAL.
  - Tabla `ursas_vault.product_catalog` con FK `tcg_game_id`, `image_filenames (jsonb)` y atributos técnicos.
  - Índices de búsqueda por juego, categoría, código de barras y trigramas en nombre.
- [x] **1.2. Migración Tenant `V11__add_shelf_and_inventory_item.sql`**:
  - Tabla `shelf` para repisas de muebles (`rack`), con soporte de repisa default (`shelf_number = 1`).
  - Tabla `inventory_item` unificada para producto sellado y stock físico.
  - Extensión de `transaction_history` con `inventory_item_id`, `quantity_before`, `quantity_delta`, `quantity_after`, `reference_order_id` para trazabilidad completa.

---

### Fase 2: Dominio y Repositorios Java (`optux-common`) - [x] COMPLETADA
- [x] **2.1. Records de Dominio Inmutables**:
  - `TcgGame.java` (`tcg_game_id`, `code`, `name`, `publisher`, `is_active`)
  - `ProductCatalog.java` (`product_id`, `tcg_game_id`, `image_filenames`, `barcode_upc`...)
  - `Shelf.java` (`shelf_id`, `rack_id`, `shelf_number`, `label`, `max_capacity`...)
  - `InventoryItem.java` (`inventory_item_id`, `product_id`, `shelf_id`, `sale_price`, `quantity`...)
  - `TransactionHistory.java` actualizado con nuevos campos y constructores sobrecargados.
- [x] **2.2. Repositorios JDBI v3 / Mappers**:
  - `TcgGameRepository.java` (findAllActive, findByCode, findById)
  - `ProductCatalogRepository.java` (findById, findByExternalId, findByBarcode, findSealedProducts, insert)
  - `ShelfRepository.java` (insert, update, delete, findById, findByRackId)
  - `InventoryItemRepository.java` (insert, update, updateQuantity, findById, findByProductId, findAvailableByShelf)

---

### Fase 3: Servicios y Controladores REST (`optux-api-read` y `optux-common`) - [x] COMPLETADA
- [x] **3.1. Servicios de Negocio**:
  - `ShelfService.java`: Manejo de repisas físicas y generación automática de repisa default en muebles.
  - `ProductCatalogService.java`: Búsqueda multi-TCG, resolución de rutas Cloudflare R2 por store.
  - `SealedInventoryService.java`: Altas, edición, ajuste de stock y registro en `transaction_history`.
- [x] **3.2. Controladores REST**:
  - `ShelfController.java`: CRUD y listado de repisas por mueble (`/ursavault/api/shelf`).
  - `ProductCatalogController.java`: Catálogo multi-TCG y gestión de inventario sellado (`/ursavault/api/products`).
  - `PublicOrderController.java`: Integración automática en `/api/stores/{storeSlug}`. Cuando un producto sellado tiene `status = 'DISPONIBLE'` y `quantity > 0`, se entrega directamente a la tienda pública con URLs resueltas de Cloudflare R2 y se genera su álbum "Producto Sellado".

---

### Fase 4: Modelos Compartidos Frontend (`packages/shared`) - [x] COMPLETADA
- [x] **4.1. Tipos TypeScript & Helpers**:
  - `packages/shared/src/models/productCatalog.ts`: Tipos `TcgGame`, `ProductCatalogItem`, `Shelf`, `InventoryItem`.
  - Helper de ruta de imágenes Cloudflare R2: `getCloudflareProductImageUrl(cdnBaseUrl, storeSlug, productId, filename)`.
  - Exportado en `packages/shared/src/models/index.ts` y `packages/shared/src/index.ts`.

---

### Fase 5: Frontend Admin (`MTGCardLocatorAdmin`) - [x] COMPLETADA
- [x] **5.1. UI Oficial Definitiva de 3 Columnas (`ProductDetailModal.vue`)**:
  - Convertida de presentación demo a **UI 100% interactiva, reactiva y conectada a API**.
  - `useProductDetailState.ts` (250 líneas): Estado reactivo, validación, cálculo dinámico de márgenes y sincronización REST.
  - `ProductCommercialCard.vue`: Edición de precio venta/costo y ajuste de existencias (Disponibles, En Tienda, En Bodega).
  - `ProductSpecsCard.vue`: Edición de categoría, edición/set, idioma, sobres por caja, etc.
  - `ProductCodesCard.vue`: UPC y SKU dinámicos con copiado al portapapeles.
  - `ProductLocationCard.vue`: Matriz 3x4 visual interactiva (N3..N1 x P1..P4), código de ubicación dinámico y botones de entrada (+1), venta (-1), guardar y eliminar.
  - `ProductImageGallery.vue`: Edición de nombre del producto, juego TCG y galería de imágenes.
- [x] **5.2. Muebles y Sidebar**:
  - `CabinetSealedProducts.vue`: Enumeración dinámica de productos en el mueble y botón de alta `+ Agregar Producto Sellado`.
  - Conexión completa en `InventoryCabinets.vue` e `Inventory.vue`.

---

### Fase 6: Frontend Public & Carrusel (`MTGCardLocatorPublic` y `MTGCardLocatorAdmin`) - [x] COMPLETADA
- [x] **6.1. Componente de Carrusel Automático**:
  - `SealedProductCarouselSlot.vue` (< 215 líneas): Rotación automática cada 1 segundo (1000ms), pausa en hover/touch, badges de stock y dots.
- [x] **6.2. Integración en Parrilla Pública**:
  - `PublicCardGrid.vue` (288 líneas): Montaje condicional automático de `<SealedProductCarouselSlot>` cuando el producto posee múltiples imágenes.
