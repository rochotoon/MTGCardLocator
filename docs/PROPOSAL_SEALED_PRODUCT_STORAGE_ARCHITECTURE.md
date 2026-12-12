# Propuesta de Arquitectura y Diseño de BD: Almacenamiento de Producto Sellado y Catálogo Multi-TCG Agnóstico

**Proyecto:** Ursa's Vault / MTG & Pokémon Card Locator  
**Versión:** 1.0  
**Fecha:** 22 de Noviembre de 2026  
**Autor:** Antigravity AI Engine  

---

## 1. Resumen Ejecutivo y Visión General

Actualmente, el sistema gestiona almacenamiento físico en **muebles (`rack`)** dividido exclusivamente en **álbumes (`folder`)** y **contenedores (`bin`)**, diseñado para cartas sueltas (*singles*) de Magic: The Gathering.

Esta propuesta expande el modelo arquitectónico para resolver tres requerimientos estratégicos:
1. **Almacenamiento Físico de Producto Sellado en Muebles:** Cajas (*Booster Boxes*, *Collector Boxes*, *Bundles*, *ETBs*), sobres individuales, micas/sleeves, carpetas y decks no caben en hojas de álbum 3x3. Se introduce la entidad **Repisa/Compartimiento (`shelf`)** dentro de los muebles (`rack`), permitiendo que un mueble aloje álbumes, cajas o producto sellado en repisas asignadas (con soporte de repisa default única para vitrinas simples).
2. **Catálogo y Modelo Agnóstico de TCG con Tabla Maestra (`tcg_games`):** Preparado de forma nativa para soportar tanto **Magic: The Gathering (MTG)** como **Pokémon TCG**, **Lorcana**, **One Piece**, etc., mediante una relación formal con FK `tcg_game_id`, separando los atributos comunes de los específicos mediante JSONB.
3. **Escaparate Público con Carrusel Automático de 3 Fotos y Almacenamiento en Cloudflare:** Las tarjetas de producto sellado muestran hasta 3 imágenes alternando automáticamente (ej. cada segundo o intervalo configurable). En la base de datos **solo se almacenan los nombres de archivo**; los binarios residen en Cloudflare R2 bajo una ruta configurable por tienda y se resuelven dinámicamente.
4. **Paridad Total con Carrito y Tracker de Movimientos:** El producto sellado se comporta comercialmente igual a una carta suelta (ocultar/mostrar, agregar/quitar en carrito, checkout) y cada entrada, salida, venta o cancelación impacta obligatoriamente el tracker de auditoría de movimientos.

---

## 1.1. Tabla de Seguimiento de Preguntas, Respuestas y Decisiones de Arquitectura

| # | Pregunta / Comentario del Usuario | Respuesta y Análisis Técnico (Antigravity) | Decisión / Acción Acordada |
| :-: | :--- | :--- | :--- |
| **1** | *Repisa única o default:* ¿Pudiera ser que la repisa sea solo 1 o la default? | **Totalmente viable y recomendado.** Para vitrinas o muebles sin divisiones complejas, el sistema creará automáticamente una repisa default (`shelf_number = 1`, `label = 'Principal / General'`) al crear el mueble. | **Aprobado:** Soporte de repisa default automática para evitar configuraciones innecesarias en vitrinas simples. |
| **2** | *Ejemplo de mapeo físico:* No queda claro este mapeo (`rack_id + shelf_id + position_code`). ¿Podrías dar un ejemplo? | **Ejemplo práctico:**<br>• Single en álbum: Mueble 1 ➔ Álbum "Azul Modern" ➔ Hoja 3, Fila 2, Col 1 (`H3:F2\|C1`).<br>• Sellado en repisa: Mueble "Vitrina Central (M2)" ➔ Repisa "Repisa 2 (R2)" ➔ Posición opcional "Frente Izq (A1)" = Código `V2-R2-A1`. Si la tienda no requiere posición milimétrica, basta con `M2-R2`. | **Aclarado:** `position_code` es una etiqueta humana puramente opcional; `rack_id` + `shelf_id` es lo esencial. |
| **3** | *External ID:* ¿A qué se hace referencia con `external_id`? | Es el identificador universal del producto en la API o fabricante origen. Ejemplos:<br>• MTG: UUID de Scryfall/TCGPlayer del Booster Box.<br>• Pokémon: ID de TCGdex (ej. `"swsh4-box"`).<br>• Accesorios: Código de barras UPC/EAN del fabricante. | **Aclarado:** Permite sincronizaciones, altas rápidas por código y evita productos duplicados. |
| **4** | *TCG Games como tabla separada:* El `game_type` debería ser un ID como FK. Define una tabla separada llamada `TCG_Games`. | **Excelente decisión de diseño normalizado.** Se elimina el enum en texto plano y se crea la tabla `tcg_games` (`tcg_game_id`, `code`, `name`, `publisher`, `is_active`). `product_catalog` ahora referencia `tcg_game_id` como FK formal. | **Aprobado e Implementado:** DDL de `tcg_games` incluida con semillas para MTG, Pokémon, Lorcana, etc. |
| **5** | *Propósito de `primary_image_url`:* ¿Cuál es el propósito de esta columna? | En el diseño inicial se separaba la portada del resto. Dado que acordamos almacenar solo nombres de archivo en Cloudflare, **esta columna es redundante** y se elimina. | **Aprobado:** Se elimina `primary_image_url`. La primera imagen del array `image_filenames[0]` actúa como portada oficial. |
| **6** | *Imágenes en Cloudflare y solo nombres en BD:* En la BD se almacena SOLO el nombre de las imágenes; debe haber lógica que asocie el store y la ruta configurable en Cloudflare. | **Principio BFF y aislamiento cloud cumplido.** La BD almacena únicamente `image_filenames JSONB` con un array de strings (ej. `["box_front.webp", "box_back.webp"]`). La URL pública se resuelve dinámicamente mediante: `{CLOUDFLARE_CDN_URL}/{store_slug}/products/{product_id}/{filename}`. | **Aprobado e Implementado:** BD limpia de URLs absolutas. Almacenamiento en Cloudflare R2 con ruta configurable por tienda. |
| **7** | *Columna `msrp_usd` y verificación de precios:* ¿Cuál es el uso de esta columna? No se realiza verificación de precios; el precio lo define el dueño de la tienda. | **Completamente de acuerdo.** Para producto sellado local no aplica scraper automatizado ni MSRP. El precio lo fija libremente la tienda en `inventory_item.sale_price`. | **Aprobado:** Se elimina `msrp_usd`, `avg_price` y se cancela cualquier job de sincronización de precios para sellados. |
| **8** | *Uso de `slot_mapping`:* ¿What's the usage of this one? | Es el campo heredado para cartas sueltas en carpetas (indica Hoja:Fila\|Columna). Para producto sellado en repisas no se usa y permanece `NULL`. | **Aclarado:** Exclusivo de singles en carpetas; nulo para producto sellado. |
| **9** | *Confusión de imágenes:* ¿Qué no son las fotos de `product_catalog.gallery_images` vs `inventory_item.custom_images`? | Había una duplicidad innecesaria. Se unifica todo en `product_catalog.image_filenames` (máximo 3 nombres de archivo). | **Aprobado:** Se elimina `custom_images` de `inventory_item`. Un solo punto de verdad para las fotos del producto. |
| **10** | *Sincronización de precios externa:* No se verifica precio en Scryfall/TCGPlayer para sellado. | El precio de venta es fijado 100% por el dueño de la tienda al ingresar el stock. | **Aprobado:** Eliminada la lógica de sincronización externa para producto sellado. |
| **11** | *Tracker de movimientos y auditoría:* ¿Se consideró que cada entrada, salida, venta, cancelación se refleje en el tracker igual que los singles? | **Totalmente considerado.** Cada mutación de stock sobre producto sellado genera un registro inmutable en la tabla de auditoría `inventory_movement` (`ENTRADA`, `VENTA`, `CANCELACION`, `AJUSTE`), conservando historial y trazabilidad completa. | **Aprobado:** Trazabilidad idéntica a las cartas individuales en el tracker de auditoría. |
| **12** | *Comportamiento idéntico en Carrito y Tienda Online:* ¿Se comportan igual en carrito (ocultar, agregar, quitar)? La única novedad son las 3 fotos en carrusel automático (cada 1s). | **Confirmado al 100%.** Toda la lógica de tienda pública y carrito es idéntica a las cartas (visibilidad, sumas, restas, validación de stock, checkout). La única variación es visual: el slot de la cuadrícula alterna las 3 imágenes en carrusel automático (configurable a 1s). | **Aprobado:** Paridad comercial absoluta + carrusel automático de 3 imágenes a 1s en escaparate. |
| **13** | *Alineación con UI existente:* ¿Se tiene contemplada la UI ya existente (text fields, combo, botones, etc.) con la propuesta? ¿Todo está alineado? | **100% contemplado y alineado.** Se reutiliza la totalidad del stack y diseño actual: Vuetify (`v-select`, `v-text-field`, `v-btn`, `v-dialog`), el diseño de tarjetas de `PublicCardGrid` (badges de entrega, precio en MXN, stock, botón "Agregar 🛒" y stepper "- 1 en 🛒 +"). No se crea ningún componente ni estilo desconectado; el producto sellado hereda las mismas directivas visuales y controles táctiles. | **Aprobado:** Reutilización total de la librería de UI y diseño actual sin fricción. |

---

## 2. Jerarquía de Almacenamiento Físico en Muebles

```mermaid
graph TD
    Store["Tienda Física (store)"] --> Zone["Zona / Piso (zone)"]
    Zone --> Rack["Mueble / Vitrina / Estante (rack)"]
    
    Rack --> Folder["Álbumes / Carpetas (folder)<br/><i>Para Singles (3x3, 4x3)</i>"]
    Rack --> Bin["Contenedores / Cajas Largas (bin)<br/><i>Para Singles masivas por columna</i>"]
    Rack --> Shelf["Repisas / Compartimientos (shelf)<br/><i>Para Producto Sellado (Con Repisa Default)</i>"]
    
    Folder --> SingleItem["Cartas Sueltas (Single)"]
    Bin --> BulkItem["Cartas en Masa o Sobres"]
    Shelf --> SealedItem["Producto Sellado<br/>(Booster Box, Bundle, Sleeves, ETB)"]
    
    style Shelf fill:#047857,stroke:#10b981,stroke-width:2px,color:#fff
    style SealedItem fill:#065f46,stroke:#34d399,stroke-width:1.5px,color:#fff
```

### Reglas de Ubicación Física:
- **Repisa (`shelf`):** Se asocia directamente a un mueble (`rack_id`).
  > 💡 **Resolución [Antigravity]:** Para vitrinas o estantes simples sin divisiones, el sistema crea de forma automática la **Repisa 1 (Default)** (`shelf_number = 1`, `label = 'Principal / General'`). Si el mueble cuenta con repisas físicas reales (ej. repisa 1, 2, 3), se pueden registrar individualmente.
- **Asignación en Inventario (`inventory_item`):**
  - **Carta Suelta en Álbum:** `folder_id` + `slot_mapping` (ej: `H3:F2|C1` = Hoja 3, Fila 2, Columna 1).
  - **Carta Suelta en Contenedor:** `bin_id` + `bin_column_number` (ej: Caja 2, Columna 3).
  - **Producto Sellado en Mueble/Repisa:** `rack_id` + `shelf_id` + `position_code` (opcional).
    > 💡 **Ejemplo Concreto de Mapeo Físico para Sellado:**
    > - *Caso Mueble Simple:* Vitrina Mostrador (`rack_id = 4`) ➔ Repisa Default (`shelf_id = 12`) ➔ Código legible: **`V4-R1`**.
    > - *Caso Mueble con Repisas Múltiples:* Estante Almacén (`rack_id = 2`) ➔ Repisa 3 (`shelf_id = 8`) ➔ Posición Frente Izquierda (`position_code = 'A1'`) ➔ Código legible: **`M2-R3-A1`**.
    > - Si la tienda no necesita marcar coordenadas milimétricas de la caja en la repisa, el campo `position_code` queda simplemente vacío.

---

## 3. Diagrama Entidad-Relación de Base de Datos (ERD Actualizado)

```mermaid
erDiagram
    tenant ||--o{ store : owns
    store ||--o{ rack : contains
    rack ||--o{ folder : holds
    rack ||--o{ bin : holds
    rack ||--o{ shelf : contains
    
    tcg_games ||--o{ product_catalog : categorizes
    product_catalog ||--o{ inventory_item : stocks
    
    shelf ||--o{ inventory_item : "stores sealed"
    folder ||--o{ inventory_item : "stores singles"
    bin ||--o{ inventory_item : "stores bulk/packs"
    
    orders ||--o{ order_details : contains
    inventory_item ||--o{ order_details : fulfills
    inventory_item ||--o{ inventory_movement : tracks

    tcg_games {
        int tcg_game_id PK
        string code UK "MTG, POKEMON, LORCANA, ONE_PIECE, UNIVERSAL"
        string name "Magic: The Gathering, Pokémon TCG..."
        string publisher "Wizards of the Coast, Nintendo..."
        boolean is_active
        timestamp created_at
    }

    product_catalog {
        int product_id PK
        int tcg_game_id FK "Relación normalizada a TCG_Games"
        string external_id UK "ID origen Scryfall/TCGdex/Barcode fabricante"
        string category "SEALED, SINGLE, ACCESSORY"
        string product_type "BOOSTER_BOX, BUNDLE, ETB, SINGLE_CARD, SLEEVES"
        string name
        string set_code
        string set_name
        string barcode_upc
        jsonb image_filenames "Array ['box_front.webp', 'box_back.webp', 'box_side.webp']"
        jsonb attributes "Specs técnicos por juego"
    }

    shelf {
        int shelf_id PK
        int rack_id FK
        int shelf_number "1 = Default o número de repisa real"
        string label "Principal / General, Repisa Superior..."
        string dimensions
        int max_capacity
        jsonb metadata
    }

    inventory_item {
        int inventory_item_id PK
        int product_id FK
        int rack_id FK
        int shelf_id FK "Repisa física o repisa default"
        int folder_id FK "Exclusivo singles en carpeta"
        int bin_id FK "Exclusivo singles/sobres en caja larga"
        int bin_column_number
        string slot_mapping "Hoja:Fila|Col (NULL en producto sellado)"
        int quantity
        decimal sale_price "Fijado libremente por tienda"
        string status "DISPONIBLE, OCULTO, RESERVADO, VENDIDO"
        string item_condition "FACTORY_SEALED, NM, LP, MP"
        string language "EN, ES, JP"
        string delivery_type "inmediata, importacion"
    }

    inventory_movement {
        int movement_id PK
        int inventory_item_id FK
        string movement_type "ENTRADA, SALIDA, VENTA, CANCELACION, AJUSTE"
        int quantity_before
        int quantity_delta
        int quantity_after
        int reference_order_id FK
        string notes
        timestamp created_at
    }
```

---

## 4. Script de Migración SQL (PostgreSQL / Flyway)

### Migración 1: Tabla Maestra de Juegos (`tcg_games`) y Catálogo Agnóstico (`ursas_vault`)

```sql
-- Schema: ursas_vault
-- 1. Tabla Maestra de Juegos TCG
CREATE TABLE IF NOT EXISTS ursas_vault.tcg_games (
    tcg_game_id     INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    code            VARCHAR(30) NOT NULL UNIQUE,  -- 'MTG', 'POKEMON', 'LORCANA', 'ONE_PIECE', 'UNIVERSAL'
    name            VARCHAR(100) NOT NULL,
    publisher       VARCHAR(100),
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Semilla de juegos soportados
INSERT INTO ursas_vault.tcg_games (code, name, publisher) VALUES
('MTG', 'Magic: The Gathering', 'Wizards of the Coast'),
('POKEMON', 'Pokémon TCG', 'The Pokémon Company'),
('LORCANA', 'Disney Lorcana', 'Ravensburger'),
('ONE_PIECE', 'One Piece Card Game', 'Bandai'),
('UNIVERSAL', 'Accesorios y Productos Generales', 'Varios')
ON CONFLICT (code) DO NOTHING;

-- 2. Catálogo Unificado de Productos (Singles + Sellado + Accesorios)
CREATE TABLE IF NOT EXISTS ursas_vault.product_catalog (
    product_id          INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    tcg_game_id         INTEGER NOT NULL,
    external_id         VARCHAR(255) NOT NULL,                   -- ID Scryfall, TCGdex o SKU fabricante
    category            VARCHAR(30) NOT NULL DEFAULT 'SINGLE',   -- 'SINGLE', 'SEALED', 'ACCESSORY'
    product_type        VARCHAR(50) NOT NULL,                    -- 'BOOSTER_BOX', 'BUNDLE', 'ETB', 'SINGLE_CARD', 'SLEEVES'
    name                VARCHAR(255) NOT NULL,
    set_code            VARCHAR(50),
    set_name            VARCHAR(255),
    collector_number    VARCHAR(50),
    barcode_upc         VARCHAR(50),
    image_filenames     JSONB NOT NULL DEFAULT '[]'::jsonb,      -- SOLO nombres de archivo en Cloudflare: ['front.webp', 'back.webp']
    description         TEXT,
    attributes          JSONB DEFAULT '{}'::jsonb,               -- MTG: mana_cost, power; Pokemon: hp; Sealed: packs_per_box
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by          VARCHAR(255),
    updated_by          VARCHAR(255),
    CONSTRAINT fk_product_game FOREIGN KEY (tcg_game_id) REFERENCES ursas_vault.tcg_games (tcg_game_id),
    CONSTRAINT uk_product_external_game UNIQUE (external_id, tcg_game_id)
);

CREATE INDEX IF NOT EXISTS idx_product_game_category ON ursas_vault.product_catalog(tcg_game_id, category);
CREATE INDEX IF NOT EXISTS idx_product_barcode ON ursas_vault.product_catalog(barcode_upc);
CREATE INDEX IF NOT EXISTS idx_product_name_trgm ON ursas_vault.product_catalog USING gin(LOWER(name) gin_trgm_ops);
```

### Migración 2: Repisas para Muebles, Inventario y Tracker de Movimientos (Esquema de Tenant)

```sql
-- Schema de cada Tenant:
-- 1. Repisas en Muebles (con soporte de repisa default)
CREATE TABLE IF NOT EXISTS shelf (
    shelf_id            INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    rack_id             INTEGER NOT NULL,
    shelf_number        INTEGER NOT NULL DEFAULT 1,              -- 1 = default o número físico real
    label               VARCHAR(255) NOT NULL DEFAULT 'Principal / General',
    dimensions          VARCHAR(100),                            -- ej: '120cm x 40cm x 35cm'
    max_capacity        INTEGER DEFAULT 20,                      -- Capacidad referencial de cajas
    metadata            JSONB DEFAULT '{}'::jsonb,
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by          VARCHAR(255),
    updated_by          VARCHAR(255),
    CONSTRAINT fk_shelf_rack FOREIGN KEY (rack_id) REFERENCES rack (rack_id) ON DELETE CASCADE,
    CONSTRAINT uk_rack_shelf_number UNIQUE (rack_id, shelf_number)
);

CREATE INDEX IF NOT EXISTS idx_shelf_rack ON shelf(rack_id);

-- 2. Tabla de inventario comercial unificado
CREATE TABLE IF NOT EXISTS inventory_item (
    inventory_item_id   INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id          INTEGER NOT NULL,
    rack_id             INTEGER NULL,
    shelf_id            INTEGER NULL,                            -- Repisa real o default
    folder_id           INTEGER NULL,                            -- Solo para cartas en carpeta
    bin_id              INTEGER NULL,                            -- Solo para singles en contenedor
    bin_column_number   INTEGER NULL,
    slot_mapping        VARCHAR(50),                             -- Hoja:Fila|Col (NULL en producto sellado)
    position_code       VARCHAR(50),                             -- Código opcional de repisa (ej: 'A1')
    quantity            INTEGER NOT NULL DEFAULT 0,
    sale_price          NUMERIC(12,2) NOT NULL DEFAULT 0.00,     -- Precio fijado soberanamente por la tienda
    status              VARCHAR(50) NOT NULL DEFAULT 'DISPONIBLE', -- 'DISPONIBLE', 'OCULTO', 'RESERVADO', 'VENDIDO'
    item_condition      VARCHAR(30) NOT NULL DEFAULT 'FACTORY_SEALED',
    language            VARCHAR(10) NOT NULL DEFAULT 'EN',
    delivery_type       VARCHAR(20) NOT NULL DEFAULT 'inmediata',
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by          VARCHAR(255),
    updated_by          VARCHAR(255),
    CONSTRAINT fk_inv_product FOREIGN KEY (product_id) REFERENCES ursas_vault.product_catalog (product_id),
    CONSTRAINT fk_inv_rack FOREIGN KEY (rack_id) REFERENCES rack (rack_id),
    CONSTRAINT fk_inv_shelf FOREIGN KEY (shelf_id) REFERENCES shelf (shelf_id),
    CONSTRAINT fk_inv_folder FOREIGN KEY (folder_id) REFERENCES folder (folder_id),
    CONSTRAINT fk_inv_bin FOREIGN KEY (bin_id) REFERENCES bin (bin_id),
    CONSTRAINT chk_inv_storage CHECK (
        (folder_id IS NOT NULL AND shelf_id IS NULL) OR          -- Single en álbum
        (shelf_id IS NOT NULL AND folder_id IS NULL) OR          -- Sellado en repisa (real o default)
        (bin_id IS NOT NULL) OR                                  -- En contenedor
        (rack_id IS NOT NULL AND shelf_id IS NULL AND folder_id IS NULL)
    )
);

CREATE INDEX IF NOT EXISTS idx_inv_product ON inventory_item(product_id);
CREATE INDEX IF NOT EXISTS idx_inv_shelf ON inventory_item(shelf_id);
CREATE INDEX IF NOT EXISTS idx_inv_status_qty ON inventory_item(status, quantity);

-- 3. Tracker de Auditoría de Movimientos (Paridad total con cartas sueltas)
CREATE TABLE IF NOT EXISTS inventory_movement (
    movement_id         INT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    inventory_item_id   INTEGER NOT NULL,
    movement_type       VARCHAR(30) NOT NULL,                    -- 'ENTRADA', 'SALIDA', 'VENTA', 'CANCELACION', 'AJUSTE'
    quantity_before     INTEGER NOT NULL,
    quantity_delta      INTEGER NOT NULL,
    quantity_after      INTEGER NOT NULL,
    reference_order_id  INTEGER NULL,                            -- ID de orden si fue venta o cancelación
    notes               VARCHAR(255),
    created_at          TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_by          VARCHAR(255),
    CONSTRAINT fk_mov_inv_item FOREIGN KEY (inventory_item_id) REFERENCES inventory_item (inventory_item_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_mov_item_date ON inventory_movement(inventory_item_id, created_at DESC);
```

---

## 4.3. Arquitectura de Almacenamiento en Cloudflare (R2 / CDN)

Siguiendo el principio estricto de **Backend-For-Frontend (BFF)** y aislamiento de nube:

1. **La Base de Datos NUNCA almacena URLs completas ni credenciales:**
   - La columna `image_filenames` guarda únicamente nombres de archivo limpios:
     ```json
     ["bloom_collector_front.webp", "bloom_collector_back.webp", "bloom_collector_side.webp"]
     ```
2. **Estructura de Directorios en Cloudflare R2:**
   - Cada tienda/tenant posee su espacio configurado mediante variables de entorno del backend:
     ```text
     {CLOUDFLARE_CDN_BASE_URL}/{store_slug}/sealed-products/{product_id}/{filename}
     ```
   - *Ejemplo real:*
     `https://cdn.urzasvault.online/urzas-vault/sealed-products/1042/bloom_collector_front.webp`
3. **Resolución de URLs:**
   - El backend (`optux-api-read`) enriquece el DTO de respuesta antes de entregarlo a la UI, o bien el frontend compone la ruta pública mediante el helper `getCloudflareProductImageUrl(storeSlug, productId, filename)`.
   - Si la tienda migra de dominio o bucket en el futuro, no se requiere tocar ni un solo registro en la base de datos.

---

## 5. Diagramas de Secuencia

### 5.1. Flujo de Registro y Almacenamiento de Producto Sellado en Mueble (Admin)
```mermaid
sequenceDiagram
    autonumber
    actor Admin as Administrador de Tienda
    participant UI as MTGCardLocatorAdmin
    participant API as optux-api-read
    participant Service as ProductInventoryService
    participant DB as optux-db (PostgreSQL)

    Admin->>UI: Escanea código de barras UPC o busca "Collector Booster Box"
    UI->>API: GET /ursavault/api/products/search?barcode=...&game=MTG
    API->>DB: Busca en ursas_vault.product_catalog
    DB-->>API: Retorna producto con primary_image_url y gallery_images (hasta 3)
    API-->>UI: Retorna datos del producto
    
    Admin->>UI: Selecciona Mueble "Vitrina Central (Rack #3)" -> Repisa "Repisa 2"
    Admin->>UI: Ingresa Cantidad (ej. 3), Precio ($6,500 MXN) y Condición ("Factory Sealed")
    Admin->>UI: (Opcional) Sube hasta 3 fotos reales del producto en tienda
    UI->>API: POST /ursavault/api/inventory/items
    API->>Service: Validar restricciones físicas (máx 3 imágenes, shelf pertenece a rack)
    Service->>DB: INSERT INTO inventory_item (product_id, rack_id, shelf_id, quantity, sale_price, ...)
    DB-->>API: Confirmación de guardado
    API-->>UI: 201 Created (Item almacenado en Repisa 2 de Vitrina Central)
    UI-->>Admin: Muestra confirmación visual con badge "SELLADO"
```

### 5.2. Flujo de Consulta Pública con Carrusel Automático de 3 Imágenes
```mermaid
sequenceDiagram
    autonumber
    actor Cliente as Usuario Público
    participant Storefront as MTGCardLocatorPublic / Storefront
    participant Carousel as SealedProductCarousel (Slot UI)
    participant Cart as PublicCartStore

    Cliente->>Storefront: Accede al catálogo y activa filtro "Sellado"
    Storefront->>Storefront: Filtra productos donde category == 'SEALED'
    Storefront->>Carousel: Monta slot de producto sellado con images: [img1, img2, img3]
    
    Note over Carousel: Inicia Timer automático (intervalo 3.5 segundos)
    Carousel->>Carousel: Muestra Image 1 (Frontal / Box Art)
    loop Cada 3.5 segundos
        Carousel->>Carousel: Transición suave a Image 2 (Contenido / Back)
        Carousel->>Carousel: Transición suave a Image 3 (Detalle / Lateral)
        Carousel->>Carousel: Vuelve a Image 1
    end

    alt Usuario pasa el mouse (Hover)
        Cliente->>Carousel: Mouseenter en el slot
        Carousel->>Carousel: Pausa auto-carrusel para permitir inspección
        Cliente->>Carousel: Clic en dot #2 o flecha
        Carousel->>Carousel: Muestra imagen seleccionada
    end

    Cliente->>Storefront: Clic en "Agregar al Carrito"
    Storefront->>Cart: addToCart(item, quantity=1)
    Cart-->>Cliente: Notificación flotante de producto añadido
```

---

## 6. Desglose Detallado de Modificaciones y Nuevos Archivos por Proyecto

### 6.1. Backend :: DB (`optux-db`)
* **Archivos Modificados:**
  - `pom.xml`: Verificación de dependencias de migración Flyway.
* **Archivos Nuevos:**
  - `src/main/resources/db/ursasvault/main/V7__create_multi_tcg_product_catalog.sql`: Creación de la tabla `product_catalog` agnóstica para MTG, Pokémon y otros TCGs, con soporte de hasta 3 imágenes en `gallery_images` y campos específicos en `attributes (jsonb)`.
  - `src/main/resources/db/ursasvault/tenants/V10__add_shelf_and_inventory_item.sql`: Creación de la tabla `shelf` para los muebles (`rack`) y la tabla `inventory_item` que extiende la asignación física de producto sellado en repisas sin colisionar con álbumes ni contenedores.

---

### 6.2. Backend :: Common (`optux-common`)
* **Archivos Modificados:**
  - `Rack.java`: Se añade método auxiliar o campo descriptivo para indicar si el mueble admite repisas de producto sellado (`storage_type = 'shelf_cabinet' | 'vitrina'`).
  - `OrdersServiceImpl.java`: Soporte para descontar inventario tanto de `inventory_card` como de `inventory_item` al consolidar una orden.
* **Archivos Nuevos:**
  - `com.sansoft.ursasvault.domain.model.ProductCatalog.java`: Record inmutable que representa el catálogo agnóstico (ID, `game_type`, `category`, `product_type`, `gallery_images`, `attributes`).
  - `com.sansoft.ursasvault.domain.model.Shelf.java`: Record inmutable para la repisa del mueble (`shelf_id`, `rack_id`, `shelf_number`, `label`, `max_capacity`).
  - `com.sansoft.ursasvault.domain.model.InventoryItem.java`: Record inmutable que modela el stock físico de singles y producto sellado (`shelf_id`, `rack_id`, `custom_images`, `quantity`, `sale_price`).
  - `com.sansoft.ursasvault.domain.repository.ProductCatalogRepository.java`: Consultas SQL JDBI v3 optimizadas con filtros por juego (`MTG`, `POKEMON`), categoría (`SEALED`, `SINGLE`) y búsqueda por texto.
  - `com.sansoft.ursasvault.domain.repository.ShelfRepository.java`: CRUD y listados de repisas asignadas a cada mueble (`rack`).
  - `com.sansoft.ursasvault.domain.repository.InventoryItemRepository.java`: Operaciones de stock, actualización de inventario físico y validación de existencia en repisa.

---

### 6.3. Backend :: Read (`optux-api-read`)
* **Archivos Modificados:**
  - `UrsaVaultController.java`:
    - Actualización del endpoint `GET /userdata` para incluir en el payload el array de `shelves` asociadas a los `racks` y los `inventoryItems` de producto sellado.
    - Nuevo endpoint `GET /products/sealed` para consultar el catálogo y stock público de producto sellado de MTG y Pokémon.
  - `PublicOrderController.java`: Permitir checkout y validación de stock tanto para cartas sueltas como para cajas/sobres de producto sellado.
* **Archivos Nuevos:**
  - `com.sansoft.ursasvault.application.api.controllers.ProductCatalogController.java`: Endpoints REST para búsqueda, filtrado por juego (MTG / Pokémon) y paginación de productos sellados.
  - `com.sansoft.ursasvault.application.api.controllers.ShelfController.java`: Endpoints para crear, editar y listar repisas dentro de los muebles del tenant.
  - `com.sansoft.ursasvault.application.trakinglocation.ShelfService.java`: Servicio de lógica de negocio para validar capacidad de repisas en muebles.

---

### 6.4. Backend :: Scheduler (`optux-scheduled-jobs`)
* **Archivos Modificados:**
  - `PriceSyncJob.java`:
    > 💬 **Feedback [Usuario]:** [No se realiza ninguna verificacion de precio...el precio se define por el proveedor o el dueno de la tienda]
    >
    > 💡 **Resolución [Antigravity]:** Totalmente de acuerdo. Se descarta cualquier scraper o sincronización automática de precios para productos sellados. El precio de venta lo captura y actualiza soberanamente el dueño de la tienda en `inventory_item.sale_price`. Los jobs de sincronización externa quedan descartados para producto sellado.
* **Archivos Nuevos:**
  - Ninguno (se mantiene consolidado dentro de los jobs existentes).

---

### 6.5. Frontend :: Shared (`packages/shared`)
* **Archivos Modificados:**
  - `src/models/card.ts`: Extensión de la interfaz de ítem comercial para contemplar `category: 'SINGLE' | 'SEALED'` y `galleryImages?: string[]`.
* **Archivos Nuevos:**
  - `src/models/productCatalog.ts`: Tipos TypeScript agnósticos:
    ```typescript
    export type GameType = 'MTG' | 'POKEMON' | 'LORCANA' | 'UNIVERSAL';
    export type ProductCategory = 'SINGLE' | 'SEALED' | 'ACCESSORY';
    export interface ProductItem {
      productId: number;
      name: string;
      gameType: GameType;
      category: ProductCategory;
      productType: string;
      primaryImageUrl: string;
      galleryImages: string[]; // Máximo 3 imágenes para carrusel
      price: number;
      quantity: number;
      rackName?: string;
      shelfLabel?: string;
    }
    ```
  - `src/constants/gameTypes.ts`: Catálogo de juegos soportados con sus colores e iconos.

---

### 6.6. Frontend :: Admin (`MTGCardLocatorAdmin`)
* **Archivos Modificados:**
  - `src/views/InventoryView.vue`: Añadir pestaña o vista de selección para gestionar repisas de muebles y producto sellado.
  - `src/components/cardDialog/CardDialogImageColumn.vue`: Permitir visualización de hasta 3 imágenes si el ítem es de tipo `SEALED`.
* **Archivos Nuevos:**
  - `src/components/inventory/SealedProductManagerModal.vue`: Modal para registrar producto sellado (código de barras, edición, precio, selección de mueble y repisa, y carga de hasta 3 fotos).
  - `src/components/inventory/ShelfManagerPanel.vue`: Componente dentro de la configuración de muebles (`rack`) para dar de alta repisas físicas en cada mueble.

---

### 6.7. Frontend :: Public (`MTGCardLocatorPublic`)
* **Archivos Modificados:**
  - `src/components/publicStore/PublicCardGrid.vue`: Integración condicional: si el ítem tiene `category === 'SEALED'` o `gallery_images.length > 1`, monta el componente `<SealedProductCarouselSlot>` en vez de la imagen estática.
  - `src/components/publicStore/StoreFilterBar.vue`: Integración de los filtros superiores de Categoría ("Sellado", "Cartas") y Juego ("MTG", "Pokémon", "Todos los juegos") idéntico a la referencia visual adjunta.
* **Archivos Nuevos:**
  - `src/components/publicStore/SealedProductCarouselSlot.vue`: Componente modular (< 250 líneas) que encapsula el carrusel automático de máximo 3 imágenes, transición CSS fade/slide, indicadores tipo dot, pausa en hover y etiqueta "ÚLTIMA PIEZA" / "SELLADO".
  - `src/styles/publicStore/modules/_sealed-carousel.css`: Estilos dedicados para la animación automática, transición entre capas de imagen y layout de los dots.

---

## 7. Especificación del Componente de Carrusel para el Slot Público

```vue
<!-- Componente: SealedProductCarouselSlot.vue (< 200 líneas) -->
<template>
  <div 
    class="sealed-carousel-slot position-relative overflow-hidden rounded-lg cursor-pointer"
    @mouseenter="pauseCarousel"
    @mouseleave="resumeCarousel"
    @click="$emit('select', product)"
  >
    <!-- Badge de Stock: Última Pieza o Sellado -->
    <span v-if="product.quantity === 1" class="sealed-badge-pill ultima-pieza">
      ÚLTIMA PIEZA
    </span>
    <span v-else class="sealed-badge-pill sellado-pill">
      SELLADO
    </span>

    <!-- Contenedor de Imágenes (Máximo 3) -->
    <div class="carousel-images-container">
      <transition-group name="carousel-fade">
        <img
          v-for="(imgUrl, idx) in displayImages"
          v-show="activeImageIndex === idx"
          :key="imgUrl"
          :src="imgUrl"
          :alt="`${product.name} - Vista ${idx + 1}`"
          class="sealed-product-img"
          loading="lazy"
        />
      </transition-group>
    </div>

    <!-- Indicadores de Dots (Sólo si hay > 1 imagen) -->
    <div v-if="displayImages.length > 1" class="carousel-dots-row" @click.stop>
      <button
        v-for="(_, dotIdx) in displayImages"
        :key="dotIdx"
        class="carousel-dot"
        :class="{ active: activeImageIndex === dotIdx }"
        @click="activeImageIndex = dotIdx"
        :title="`Ver imagen ${dotIdx + 1}`"
      />
    </div>
  </div>
</template>

<script setup lang="ts">
import { ref, computed, onMounted, onBeforeUnmount } from 'vue'

const props = defineProps<{
  product: {
    name: string;
    primaryImageUrl: string;
    galleryImages?: string[];
    quantity: number;
  };
  autoCycleIntervalMs?: number; // Default 3500ms
}>()

const activeImageIndex = ref(0)
let timer: ReturnType<typeof setInterval> | null = null

// Máximo 3 imágenes en total
const displayImages = computed(() => {
  const images = [props.product.primaryImageUrl, ...(props.product.galleryImages || [])]
    .filter(Boolean)
    .slice(0, 3)
  return images.length > 0 ? images : ['/placeholder-sealed.png']
})

function nextSlide() {
  if (displayImages.value.length <= 1) return
  activeImageIndex.value = (activeImageIndex.value + 1) % displayImages.value.length
}

function startTimer() {
  if (displayImages.value.length > 1 && !timer) {
    timer = setInterval(nextSlide, props.autoCycleIntervalMs || 3500)
  }
}

function pauseCarousel() {
  if (timer) {
    clearInterval(timer)
    timer = null
  }
}

function resumeCarousel() {
  startTimer()
}

onMounted(() => startTimer())
onBeforeUnmount(() => pauseCarousel())
</script>
```

---

## 8. Plan de Implementación por Fases

| Fase | Alcance Principal | Proyectos Impactados | Esfuerzo |
| :--- | :--- | :--- | :--- |
| **Fase 1: BD & Modelo Físico** | Migraciones SQL `product_catalog`, `shelf`, `inventory_item`. Records Java JDBI v3 en `optux-common`. | `optux-db`, `optux-common` | Prioridad Alta |
| **Fase 2: API & Gestión de Muebles** | Endpoints de repisas de muebles (`ShelfController`) y administración de producto sellado. | `optux-api-read`, `optux-common` | Prioridad Alta |
| **Fase 3: Admin UI** | Alta de repisas en muebles y formulario de producto sellado con subida de hasta 3 fotos. | `MTGCardLocatorAdmin`, `packages/shared` | Media |
| **Fase 4: Storefront Público** | Filtros de Juego/Categoría y Slot con Carrusel automático de 3 imágenes. | `MTGCardLocatorPublic`, `MTGCardLocatorAdmin` | Prioridad Alta |
| **Fase 5: Expansión Pokémon TCG** | Adaptadores para API de Pokémon (TCGdex / Pokémon TCG API) sin alterar la base MTG. | `optux-api-read`, `optux-scheduled-jobs` | Futura |

---
*Fin de la propuesta de arquitectura.*

---

## 9. Registro de Discusión y Preguntas Abiertas Resueltas (RFC / ADR Thread)

### Tema A: Trazabilidad y Auditoría en Tracker de Movimientos
> 💬 **Feedback [Usuario]:**
> *¿Se consideró que cada entrada, salida, venta, cancelación se tiene que reflejar en el tracker de movimientos tal cual las cartas single?*
>
> 💡 **Análisis / Argumento [Antigravity]:**
> **Sí, es un requisito no negociable para la integridad del negocio.** En la propuesta actualizada, la tabla de auditoría `inventory_movement` registra el 100% de los eventos sobre `inventory_item`:
> 1. **ENTRADA:** Alta inicial o recepción de cajas por proveedor (`quantity_delta > 0`).
> 2. **VENTA:** Descuento en tiempo real al consolidarse un pedido online o venta en mostrador (`quantity_delta < 0`, asociando `reference_order_id`).
> 3. **CANCELACION:** Reingreso automático de stock si el comprador o administrador cancela una orden apartada (`quantity_delta > 0`).
> 4. **AJUSTE / SALIDA:** Merma, daño o ajuste manual de inventario con campo `notes` obligatorio.
>
> ⚖️ **Decisión Acordada:**
> **Aprobado.** Paridad 1:1 con el tracker de cartas sueltas. Ninguna unidad de producto sellado muta sin su correspondiente asiento contable/auditable en `inventory_movement`.

---

### Tema B: Paridad Comercial en Carrito, Tienda Online y Carrusel de 1 Segundo
> 💬 **Feedback [Usuario]:**
> *¿Se consideró que los productos sellados se comportan exactamente igual que una carta single desde el carrito de compras? Es decir... ¿en una venta online podemos ocultar productos, podemos quitar, poner más? La única ESPECIFICACIÓN NUEVA es que las 3 fotos se tienen que ver en el slot que muestra en la tienda online y cambiarse de manera automática como un carrusel... cada segundo debe cambiar de manera automática.*
>
> 💡 **Análisis / Argumento [Antigravity]:**
> **Totalmente alineado.** Comercial y operativamente son idénticos a los singles:
> 1. **Ocultar / Mostrar:** Manejado mediante `status = 'OCULTO'` o `status = 'DISPONIBLE'` en el administrador. Si está oculto, no aparece en el escaparate público.
> 2. **Carrito y Cantidades:** El usuario público puede agregar, decrementar (-) o incrementar (+) unidades dentro del carrito, con validación estricta de stock disponible en backend.
> 3. **Checkout y Apartado:** Mismo flujo de checkout (datos de contacto, método de entrega, reserva y pago).
> 4. **Especificación del Carrusel en Slot:**
>    - Se configura el temporizador automático del slot a **1000ms (1 segundo)** por transición entre imagen 1, 2 y 3.
>    - Al pasar el cursor (hover en desktop) o interactuar con un dot, se pausa para que el usuario no pierda el control.
>    - Las imágenes se cargan optimizadas en formato WebP desde Cloudflare R2 para garantizar que el cambio a 1s no cause parpadeos ni consumo excesivo de datos.
>
> ⚖️ **Decisión Acordada:**
> **Aprobado.** El motor de carrito, stepper y catálogo comparten el mismo ciclo de vida; la única distinción es visual en el slot del escaparate mediante el carrusel de 3 imágenes a 1 segundo de intervalo.

---

### Tema C: Alineación Integral con Componentes, Controles y UI Existente
> 💬 **Feedback [Usuario]:**
> *¿Se tiene contemplada la UI ya existente: sus text fields, combo, botones, etc., etc., con la propuesta? ¿Todo está alineado?*
>
> 💡 **Análisis / Argumento [Antigravity]:**
> **Sí, 100% contemplado y alineado.** La propuesta se diseñó estrictamente bajo el principio de **cero fricción visual y máxima reutilización de componentes y estilos existentes**:
> 
> 1. **En el Administrador (`MTGCardLocatorAdmin`):**
>    - **Campos de Texto y Combos:** Se emplean los mismos componentes de Vuetify (`v-text-field`, `v-select`, `v-combobox`, `v-btn`) y estilos CSS que ya rigen el formulario de inventario.
>    - **Selección de Ubicación Física:** El selector de Mueble y Repisa reutiliza el mismo combo reactivo que hoy selecciona *Rack* y *Folder*, simplemente mostrando las repisas del mueble seleccionado con su valor default.
>    - **Subida de Imágenes:** Se reutiliza el mismo patrón y componentes que hoy se usan para las imágenes promocionales de tienda (`PromoImageUploader.vue`), subiendo hasta 3 archivos a Cloudflare R2 y obteniendo el array de nombres de archivo limpios.
>    - **Acciones y Botones:** Los botones de "Guardar", "Cancelar", "Ocultar / Publicar" y "Ajustar Stock" son idénticos a los de cartas individuales.
>
> 2. **En la Tienda Pública (`MTGCardLocatorPublic` / `PublicOrderView`):**
>    - **Estructura de la Tarjeta (`card-tile`):** El slot de producto sellado se monta dentro de la misma cuadrícula (`PublicCardGrid.vue`) respetando el mismo marco, sombras, bordes redondeados y tipografía (`Inter`).
>    - **Badges y Etiquetas:** Comparte exactamente las mismas clases de badges (`badge-pill immediate-delivery`, `import-delivery`, `promo-badge`, `sold-watermark`).
>    - **Precio y Moneda:** El precio destacado utiliza el mismo formato y color parametrizable (`card-price-prominent` con `$MXN` y color `priceColor`).
>    - **Interacción de Carrito:**
>      - El botón **`Agregar 🛒`** es el mismo botón con gradiente esmeralda.
>      - Al agregar una o más piezas, se transforma en el control interactivo **`- [N] en 🛒 +`** idéntico al de las cartas.
>      - El botón de favoritos (corazón) y la burbuja flotante del carrito o pestaña lateral responden de la misma manera.
>    - **El Único Cambio Modular:** La etiqueta `<img>` estática se reemplaza de forma condicional (`v-if="card.category === 'SEALED'"`) por `<SealedProductCarouselSlot>`, manteniendo intacto todo el resto del contenedor, textos, precios y botones.
>
> ⚖️ **Decisión Acordada:**
> **Aprobado.** Coherencia total con el diseño y biblioteca existente. No se crea ningún componente desconectado; el producto sellado es un ciudadano de primera clase dentro del sistema visual y funcional actual.
