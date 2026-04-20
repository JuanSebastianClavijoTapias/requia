const { onObjectFinalized } = require("firebase-functions/v2/storage");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const admin = require("firebase-admin");
const { OpenAI } = require("openai");
const Anthropic = require("@anthropic-ai/sdk").default;
const {
  Document,
  Packer,
  Paragraph,
  TextRun,
  Table,
  TableRow,
  TableCell,
  WidthType,
  AlignmentType,
  HeadingLevel,
  BorderStyle,
  Footer,
  PageNumber,
  NumberFormat,
  Header,
} = require("docx");
const os = require("os");
const path = require("path");
const fs = require("fs");

admin.initializeApp();
const db = admin.firestore();
const storage = admin.storage();

// API keys como secretos de Cloud Functions
const OPENAI_API_KEY = defineSecret("OPENAI_API_KEY");
const ANTHROPIC_API_KEY = defineSecret("ANTHROPIC_API_KEY");

// ═══════════════════════════════════════════════════════════════
// FUNCIÓN 1: processAudio
// Se dispara automáticamente cuando se sube un audio a Storage
// Pipeline: audio → Whisper → Claude → .docx → Storage → Firestore
// ═══════════════════════════════════════════════════════════════

exports.processAudio = onObjectFinalized(
  {
    region: "us-central1",
    timeoutSeconds: 540, // 9 minutos max
    memory: "1GiB",
    secrets: [OPENAI_API_KEY, ANTHROPIC_API_KEY],
  },
  async (event) => {
    const filePath = event.data.name; // audios/{projectId}/{meetingId}/audio.m4a
    const contentType = event.data.contentType;

    // Solo procesar archivos de audio en la carpeta correcta
    if (!filePath.startsWith("audios/")) return;
    if (!contentType || !contentType.startsWith("audio/")) return;

    // Extraer IDs de la ruta
    const parts = filePath.split("/");
    if (parts.length < 3) return;
    const projectId = parts[1];
    const meetingId = parts[2];

    const meetingRef = db
      .collection("projects")
      .doc(projectId)
      .collection("meetings")
      .doc(meetingId);

    try {
      // ── Paso 1: Actualizar estado a "procesando" ──
      await meetingRef.update({ status: "procesando" });
      console.log(`Procesando audio para proyecto=${projectId}, meeting=${meetingId}`);

      // ── Paso 2: Descargar audio a archivo temporal ──
      const tempFilePath = path.join(os.tmpdir(), `audio_${meetingId}.m4a`);
      const bucket = storage.bucket();
      await bucket.file(filePath).download({ destination: tempFilePath });
      console.log("Audio descargado a:", tempFilePath);

      // ── Paso 3: Transcribir con Whisper API ──
      let transcription;
      try {
        transcription = await transcribeWithWhisper(tempFilePath);
        console.log("Transcripción completada, longitud:", transcription.length);
      } catch (err) {
        console.error("Error en Whisper:", err);
        await meetingRef.update({
          status: "error",
          errorMessage: "Error al transcribir el audio: " + err.message,
        });
        return;
      }

      // Guardar transcripción en Firestore
      await meetingRef.update({ transcription });

      // ── Paso 4: Analizar con Claude API ──
      let requirements;
      try {
        requirements = await analyzeWithClaude(transcription);
        console.log("Análisis con Claude completado");
      } catch (err) {
        console.error("Error en Claude:", err);
        await meetingRef.update({
          status: "error",
          errorMessage: "Error al analizar requisitos: " + err.message,
        });
        return;
      }

      // Guardar requisitos en subcolección
      await meetingRef.collection("requirements").doc("main").set(requirements);

      // ── Paso 5: Generar documento .docx ──
      let docxBuffer;
      try {
        // Obtener info del proyecto
        const projectDoc = await db.collection("projects").doc(projectId).get();
        const projectData = projectDoc.data() || {};

        docxBuffer = await generateDocx(requirements, {
          projectName: projectData.nombre || "Proyecto",
          clientName: projectData.cliente || "Cliente",
          date: projectData.fecha
            ? projectData.fecha.toDate().toLocaleDateString("es-ES")
            : new Date().toLocaleDateString("es-ES"),
        });
        console.log("Documento .docx generado");
      } catch (err) {
        console.error("Error generando .docx:", err);
        await meetingRef.update({
          status: "error",
          errorMessage: "Error al generar documento: " + err.message,
        });
        return;
      }

      // ── Paso 6: Subir .docx a Storage ──
      const docxPath = `documents/${projectId}/${meetingId}/requisitos.docx`;
      const docxFile = bucket.file(docxPath);
      await docxFile.save(docxBuffer, {
        metadata: { contentType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document" },
      });

      const [docxUrl] = await docxFile.getSignedUrl({
        action: "read",
        expires: "03-01-2030",
      });

      // ── Paso 7: Actualizar Firestore con estado completado ──
      await meetingRef.update({
        status: "completado",
        docxUrl: docxUrl,
      });

      // ── Paso 8: Eliminar audio original por privacidad ──
      try {
        await bucket.file(filePath).delete();
        console.log("Audio eliminado por privacidad");
      } catch (err) {
        console.warn("No se pudo eliminar audio:", err.message);
      }

      // Limpiar archivo temporal
      fs.unlinkSync(tempFilePath);

      console.log(`Pipeline completado para meeting=${meetingId}`);
    } catch (err) {
      console.error("Error general en pipeline:", err);
      await meetingRef.update({
        status: "error",
        errorMessage: "Error inesperado: " + err.message,
      });
    }
  }
);

// ═══════════════════════════════════════════════════════════════
// FUNCIÓN 2: generateDocument (HTTP Callable)
// Para regenerar manualmente el .docx
// ═══════════════════════════════════════════════════════════════

exports.generateDocument = onCall(
  {
    region: "us-central1",
    timeoutSeconds: 120,
    memory: "512MiB",
    secrets: [ANTHROPIC_API_KEY],
  },
  async (request) => {
    // Verificar autenticación
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Debes iniciar sesión.");
    }

    const { projectId, meetingId } = request.data;
    if (!projectId || !meetingId) {
      throw new HttpsError("invalid-argument", "projectId y meetingId son requeridos.");
    }

    const meetingRef = db
      .collection("projects")
      .doc(projectId)
      .collection("meetings")
      .doc(meetingId);

    try {
      // Obtener requisitos existentes
      const reqDoc = await meetingRef.collection("requirements").doc("main").get();
      if (!reqDoc.exists) {
        throw new HttpsError("not-found", "No se encontraron requisitos para esta reunión.");
      }

      const requirements = reqDoc.data();
      const projectDoc = await db.collection("projects").doc(projectId).get();
      const projectData = projectDoc.data() || {};

      // Regenerar .docx
      const docxBuffer = await generateDocx(requirements, {
        projectName: projectData.nombre || "Proyecto",
        clientName: projectData.cliente || "Cliente",
        date: projectData.fecha
          ? projectData.fecha.toDate().toLocaleDateString("es-ES")
          : new Date().toLocaleDateString("es-ES"),
      });

      // Subir a Storage
      const bucket = storage.bucket();
      const docxPath = `documents/${projectId}/${meetingId}/requisitos.docx`;
      const docxFile = bucket.file(docxPath);
      await docxFile.save(docxBuffer, {
        metadata: { contentType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document" },
      });

      const [docxUrl] = await docxFile.getSignedUrl({
        action: "read",
        expires: "03-01-2030",
      });

      await meetingRef.update({ docxUrl });

      return { success: true, docxUrl };
    } catch (err) {
      console.error("Error regenerando documento:", err);
      throw new HttpsError("internal", err.message);
    }
  }
);

// ═══════════════════════════════════════════════════════════════
// FUNCIONES AUXILIARES
// ═══════════════════════════════════════════════════════════════

/**
 * Transcribe audio usando OpenAI Whisper API.
 */
async function transcribeWithWhisper(audioFilePath) {
  const openai = new OpenAI({ apiKey: OPENAI_API_KEY.value() });

  const transcription = await openai.audio.transcriptions.create({
    file: fs.createReadStream(audioFilePath),
    model: "whisper-1",
    language: "es",
    response_format: "text",
  });

  return transcription;
}

/**
 * Analiza la transcripción con Anthropic Claude y devuelve JSON estructurado.
 */
async function analyzeWithClaude(transcription) {
  const anthropic = new Anthropic({ apiKey: ANTHROPIC_API_KEY.value() });

  const prompt = `Eres un analista de requisitos de software experto. 
Se te proporciona la transcripción de una reunión entre un equipo de desarrollo 
de software y un cliente. Tu tarea es extraer y estructurar todos los requisitos 
del sistema que se discutieron.

Analiza cuidadosamente la transcripción y genera un JSON con la siguiente estructura exacta.
Sé exhaustivo y profesional. Identifica requisitos implícitos y explícitos.
Asigna prioridades basándote en el énfasis que el cliente puso en cada punto.

IMPORTANTE: Responde ÚNICAMENTE con el JSON válido, sin texto adicional, sin markdown, sin bloques de código.

Estructura del JSON:
{
  "resumen": "Resumen ejecutivo de la reunión en 2-3 párrafos",
  "problemas_identificados": ["Problema 1", "Problema 2"],
  "usuarios_del_sistema": ["Tipo de usuario 1", "Tipo de usuario 2"],
  "requisitos_funcionales": [
    {"id": "RF01", "descripcion": "Descripción clara del requisito", "prioridad": "Alta"}
  ],
  "requisitos_no_funcionales": [
    {"id": "RNF01", "descripcion": "Descripción del requisito no funcional", "prioridad": "Media"}
  ],
  "historias_de_usuario": [
    {
      "id": "HU01",
      "como": "tipo de usuario",
      "quiero": "acción que desea realizar",
      "para": "beneficio que obtiene",
      "criterios_aceptacion": ["Criterio 1", "Criterio 2"]
    }
  ],
  "casos_de_uso": [
    {
      "id": "CU01",
      "nombre": "Nombre del caso de uso",
      "actor": "Actor principal",
      "flujo_principal": ["Paso 1", "Paso 2"],
      "flujo_alternativo": ["Alternativa 1"]
    }
  ],
  "restricciones": ["Restricción 1"],
  "supuestos": ["Supuesto 1"],
  "proximos_pasos": ["Paso sugerido 1"]
}

Transcripción de la reunión:
---
${transcription}
---`;

  const message = await anthropic.messages.create({
    model: "claude-sonnet-4-20250514",
    max_tokens: 8000,
    messages: [
      {
        role: "user",
        content: prompt,
      },
    ],
  });

  const responseText = message.content[0].text.trim();

  // Intentar parsear el JSON
  let requirements;
  try {
    requirements = JSON.parse(responseText);
  } catch {
    // Si Claude devolvió el JSON envuelto en markdown, extraerlo
    const jsonMatch = responseText.match(/\{[\s\S]*\}/);
    if (jsonMatch) {
      requirements = JSON.parse(jsonMatch[0]);
    } else {
      throw new Error("Claude no devolvió un JSON válido");
    }
  }

  return requirements;
}

/**
 * Genera un documento .docx profesional con los requisitos.
 */
async function generateDocx(requirements, projectInfo) {
  const {
    resumen,
    problemas_identificados = [],
    usuarios_del_sistema = [],
    requisitos_funcionales = [],
    requisitos_no_funcionales = [],
    historias_de_usuario = [],
    casos_de_uso = [],
    restricciones = [],
    supuestos = [],
    proximos_pasos = [],
  } = requirements;

  // Estilos de tabla
  const tableBorders = {
    top: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
    bottom: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
    left: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
    right: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
    insideHorizontal: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
    insideVertical: { style: BorderStyle.SINGLE, size: 1, color: "999999" },
  };

  const headerCellShading = { fill: "1A73E8", color: "FFFFFF" };

  function headerCell(text) {
    return new TableCell({
      children: [
        new Paragraph({
          children: [
            new TextRun({
              text,
              bold: true,
              color: "FFFFFF",
              font: "Calibri",
              size: 22,
            }),
          ],
        }),
      ],
      shading: headerCellShading,
      width: { size: 3000, type: WidthType.DXA },
    });
  }

  function cell(text) {
    return new TableCell({
      children: [
        new Paragraph({
          children: [
            new TextRun({ text, font: "Calibri", size: 22 }),
          ],
        }),
      ],
      width: { size: 3000, type: WidthType.DXA },
    });
  }

  function prioridadCell(prioridad) {
    const colorMap = { Alta: "FF0000", Media: "FF8C00", Baja: "008000" };
    return new TableCell({
      children: [
        new Paragraph({
          children: [
            new TextRun({
              text: prioridad,
              bold: true,
              color: colorMap[prioridad] || "000000",
              font: "Calibri",
              size: 22,
            }),
          ],
          alignment: AlignmentType.CENTER,
        }),
      ],
      width: { size: 1500, type: WidthType.DXA },
    });
  }

  // ── Construir secciones del documento ──

  const children = [];

  // 1. PORTADA
  children.push(
    new Paragraph({ spacing: { before: 3000 } }),
    new Paragraph({
      children: [
        new TextRun({
          text: "[ LOGO ]",
          font: "Calibri",
          size: 28,
          color: "999999",
          italics: true,
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({ spacing: { before: 600 } }),
    new Paragraph({
      children: [
        new TextRun({
          text: "DOCUMENTO DE REQUISITOS",
          bold: true,
          font: "Calibri",
          size: 56,
          color: "1A73E8",
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({ spacing: { before: 300 } }),
    new Paragraph({
      children: [
        new TextRun({
          text: projectInfo.projectName,
          font: "Calibri",
          size: 36,
          bold: true,
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({
      children: [
        new TextRun({
          text: `Cliente: ${projectInfo.clientName}`,
          font: "Calibri",
          size: 28,
          color: "555555",
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({
      children: [
        new TextRun({
          text: `Fecha: ${projectInfo.date}`,
          font: "Calibri",
          size: 24,
          color: "777777",
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({ spacing: { before: 400 } }),
    new Paragraph({
      children: [
        new TextRun({
          text: "Generado automáticamente por ReqAI",
          font: "Calibri",
          size: 20,
          color: "999999",
          italics: true,
        }),
      ],
      alignment: AlignmentType.CENTER,
    }),
    new Paragraph({ pageBreakBefore: true }) // Salto de página
  );

  // 2. RESUMEN EJECUTIVO
  children.push(
    new Paragraph({
      text: "1. Resumen Ejecutivo",
      heading: HeadingLevel.HEADING_1,
      spacing: { after: 200 },
    }),
    new Paragraph({
      children: [new TextRun({ text: resumen, font: "Calibri", size: 24 })],
      spacing: { after: 300 },
    })
  );

  // 3. PROBLEMAS Y NECESIDADES
  children.push(
    new Paragraph({
      text: "2. Problemas y Necesidades Identificados",
      heading: HeadingLevel.HEADING_1,
      spacing: { after: 200 },
    })
  );
  problemas_identificados.forEach((p, i) => {
    children.push(
      new Paragraph({
        children: [new TextRun({ text: `${i + 1}. ${p}`, font: "Calibri", size: 24 })],
        spacing: { after: 100 },
      })
    );
  });

  // 4. USUARIOS DEL SISTEMA
  children.push(
    new Paragraph({
      text: "3. Usuarios del Sistema (Actores)",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  usuarios_del_sistema.forEach((u) => {
    children.push(
      new Paragraph({
        children: [new TextRun({ text: `• ${u}`, font: "Calibri", size: 24 })],
        spacing: { after: 80 },
      })
    );
  });

  // 5. REQUISITOS FUNCIONALES
  children.push(
    new Paragraph({
      text: "4. Requisitos Funcionales",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  if (requisitos_funcionales.length > 0) {
    const rfRows = [
      new TableRow({
        children: [headerCell("ID"), headerCell("Descripción"), headerCell("Prioridad")],
        tableHeader: true,
      }),
      ...requisitos_funcionales.map(
        (r) =>
          new TableRow({
            children: [cell(r.id), cell(r.descripcion), prioridadCell(r.prioridad)],
          })
      ),
    ];
    children.push(
      new Table({
        rows: rfRows,
        width: { size: 9000, type: WidthType.DXA },
        borders: tableBorders,
      })
    );
  }

  // 6. REQUISITOS NO FUNCIONALES
  children.push(
    new Paragraph({
      text: "5. Requisitos No Funcionales",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  if (requisitos_no_funcionales.length > 0) {
    const rnfRows = [
      new TableRow({
        children: [headerCell("ID"), headerCell("Descripción"), headerCell("Prioridad")],
        tableHeader: true,
      }),
      ...requisitos_no_funcionales.map(
        (r) =>
          new TableRow({
            children: [cell(r.id), cell(r.descripcion), prioridadCell(r.prioridad)],
          })
      ),
    ];
    children.push(
      new Table({
        rows: rnfRows,
        width: { size: 9000, type: WidthType.DXA },
        borders: tableBorders,
      })
    );
  }

  // 7. HISTORIAS DE USUARIO
  children.push(
    new Paragraph({
      text: "6. Historias de Usuario",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  historias_de_usuario.forEach((h) => {
    children.push(
      new Paragraph({
        text: `${h.id}`,
        heading: HeadingLevel.HEADING_2,
        spacing: { before: 200, after: 100 },
      }),
      new Paragraph({
        children: [
          new TextRun({ text: "Como ", bold: true, font: "Calibri", size: 24 }),
          new TextRun({ text: h.como, font: "Calibri", size: 24 }),
          new TextRun({ text: ", quiero ", bold: true, font: "Calibri", size: 24 }),
          new TextRun({ text: h.quiero, font: "Calibri", size: 24 }),
          new TextRun({ text: ", para ", bold: true, font: "Calibri", size: 24 }),
          new TextRun({ text: `${h.para}.`, font: "Calibri", size: 24 }),
        ],
        spacing: { after: 100 },
      }),
      new Paragraph({
        children: [
          new TextRun({
            text: "Criterios de aceptación:",
            bold: true,
            font: "Calibri",
            size: 24,
          }),
        ],
        spacing: { after: 50 },
      })
    );
    (h.criterios_aceptacion || []).forEach((c) => {
      children.push(
        new Paragraph({
          children: [new TextRun({ text: `  ✓ ${c}`, font: "Calibri", size: 22 })],
          spacing: { after: 50 },
        })
      );
    });
  });

  // 8. CASOS DE USO
  children.push(
    new Paragraph({
      text: "7. Casos de Uso",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  casos_de_uso.forEach((cu) => {
    children.push(
      new Paragraph({
        text: `${cu.id} — ${cu.nombre}`,
        heading: HeadingLevel.HEADING_2,
        spacing: { before: 200, after: 100 },
      }),
      new Paragraph({
        children: [
          new TextRun({ text: "Actor: ", bold: true, font: "Calibri", size: 24 }),
          new TextRun({ text: cu.actor, font: "Calibri", size: 24 }),
        ],
        spacing: { after: 100 },
      }),
      new Paragraph({
        children: [
          new TextRun({
            text: "Flujo principal:",
            bold: true,
            font: "Calibri",
            size: 24,
          }),
        ],
        spacing: { after: 50 },
      })
    );
    (cu.flujo_principal || []).forEach((paso, i) => {
      children.push(
        new Paragraph({
          children: [
            new TextRun({ text: `  ${i + 1}. ${paso}`, font: "Calibri", size: 22 }),
          ],
          spacing: { after: 50 },
        })
      );
    });
    if (cu.flujo_alternativo && cu.flujo_alternativo.length > 0) {
      children.push(
        new Paragraph({
          children: [
            new TextRun({
              text: "Flujo alternativo:",
              bold: true,
              font: "Calibri",
              size: 24,
            }),
          ],
          spacing: { before: 100, after: 50 },
        })
      );
      cu.flujo_alternativo.forEach((alt) => {
        children.push(
          new Paragraph({
            children: [new TextRun({ text: `  • ${alt}`, font: "Calibri", size: 22 })],
            spacing: { after: 50 },
          })
        );
      });
    }
  });

  // 9. RESTRICCIONES Y SUPUESTOS
  children.push(
    new Paragraph({
      text: "8. Restricciones y Supuestos",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  if (restricciones.length > 0) {
    children.push(
      new Paragraph({
        text: "Restricciones:",
        heading: HeadingLevel.HEADING_2,
        spacing: { after: 100 },
      })
    );
    restricciones.forEach((r) => {
      children.push(
        new Paragraph({
          children: [new TextRun({ text: `• ${r}`, font: "Calibri", size: 24 })],
          spacing: { after: 80 },
        })
      );
    });
  }
  if (supuestos.length > 0) {
    children.push(
      new Paragraph({
        text: "Supuestos:",
        heading: HeadingLevel.HEADING_2,
        spacing: { after: 100 },
      })
    );
    supuestos.forEach((s) => {
      children.push(
        new Paragraph({
          children: [new TextRun({ text: `• ${s}`, font: "Calibri", size: 24 })],
          spacing: { after: 80 },
        })
      );
    });
  }

  // 10. PRÓXIMOS PASOS
  children.push(
    new Paragraph({
      text: "9. Próximos Pasos Sugeridos",
      heading: HeadingLevel.HEADING_1,
      spacing: { before: 300, after: 200 },
    })
  );
  proximos_pasos.forEach((p, i) => {
    children.push(
      new Paragraph({
        children: [new TextRun({ text: `${i + 1}. ${p}`, font: "Calibri", size: 24 })],
        spacing: { after: 100 },
      })
    );
  });

  // ── Crear el documento ──
  const doc = new Document({
    creator: "ReqAI",
    title: `Requisitos - ${projectInfo.projectName}`,
    description: "Documento de requisitos generado automáticamente por ReqAI",
    styles: {
      default: {
        document: {
          run: {
            font: "Calibri",
            size: 24,
          },
        },
        heading1: {
          run: {
            font: "Calibri",
            size: 32,
            bold: true,
            color: "1A73E8",
          },
        },
        heading2: {
          run: {
            font: "Calibri",
            size: 28,
            bold: true,
            color: "333333",
          },
        },
      },
    },
    sections: [
      {
        properties: {
          page: {
            margin: {
              top: 1440,    // 1 pulgada
              right: 1440,
              bottom: 1440,
              left: 1440,
            },
          },
        },
        footers: {
          default: new Footer({
            children: [
              new Paragraph({
                children: [
                  new TextRun({
                    text: "Generado automáticamente por ReqAI",
                    font: "Calibri",
                    size: 18,
                    color: "999999",
                    italics: true,
                  }),
                ],
                alignment: AlignmentType.CENTER,
              }),
            ],
          }),
        },
        children,
      },
    ],
  });

  const buffer = await Packer.toBuffer(doc);
  return buffer;
}
