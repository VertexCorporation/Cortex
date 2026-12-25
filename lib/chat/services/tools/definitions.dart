part of '../tools.dart';

List<Map<String, dynamic>> _definitionsGetLocalizedToolsJson(
    String langCode, AppLocalizations l10n) {
  return [
    {
      'type': 'function',
      'function': {
        'name': 'read_document',
        'description':
            '${l10n.toolReadDocumentDescription} Use the exact document_scope shown with the attachment. Read the file before answering detailed questions about its contents.',
        'parameters': {
          'type': 'object',
          'properties': {
            'document_scope': {
              'type': 'string',
              'description':
                  'Opaque document scope shown in the attachment marker. Copy it exactly.',
            },
            'document_index': {
              'type': 'integer',
              'description': l10n.toolReadDocumentIndexParam,
            }
          },
          'required': ['document_scope']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'create_document',
        'description':
            'Create a real downloadable document file on the user device. Use when the user asks you to create/export a PDF, Word DOCX, Excel XLSX, PowerPoint PPTX, TXT, Markdown, CSV, or JSON file. Prefer structured sections/tables/sheets/slides instead of putting formatting instructions into content text.',
        'parameters': {
          'type': 'object',
          'properties': {
            'format': {
              'type': 'string',
              'enum': ['pdf', 'docx', 'xlsx', 'pptx', 'txt', 'md', 'csv', 'json'],
              'description': 'Output file format.'
            },
            'file_name': {
              'type': 'string',
              'description': 'Optional safe file name including or excluding extension.'
            },
            'title': {
              'type': 'string',
              'description': 'Document title.'
            },
            'content': {
              'type': 'string',
              'description': 'Main body or introductory content.'
            },
            'sections': {
              'type': 'array',
              'description': 'For PDF/DOCX/TXT/MD: ordered document sections.',
              'items': {
                'type': 'object',
                'properties': {
                  'heading': {'type': 'string'},
                  'body': {'type': 'string'}
                }
              }
            },
            'tables': {
              'type': 'array',
              'description': 'For PDF/DOCX: structured tables.',
              'items': {
                'type': 'object',
                'properties': {
                  'headers': {'type': 'array', 'items': {}},
                  'rows': {
                    'type': 'array',
                    'items': {'type': 'array', 'items': {}}
                  }
                }
              }
            },
            'sheets': {
              'type': 'array',
              'description': 'For XLSX: workbook sheets with row arrays.',
              'items': {
                'type': 'object',
                'properties': {
                  'name': {'type': 'string'},
                  'rows': {
                    'type': 'array',
                    'items': {'type': 'array', 'items': {}}
                  }
                }
              }
            },
            'rows': {
              'type': 'array',
              'description': 'Simple rows for a single-sheet XLSX or CSV.',
              'items': {'type': 'array', 'items': {}}
            },
            'slides': {
              'type': 'array',
              'description': 'For PPTX: ordered slides.',
              'items': {
                'type': 'object',
                'properties': {
                  'title': {'type': 'string'},
                  'body': {'type': 'string'},
                  'bullets': {'type': 'array', 'items': {'type': 'string'}}
                }
              }
            },
            'data': {
              'description': 'Arbitrary JSON value when format=json.'
            }
          },
          'required': ['format']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'edit_document',
        'description':
            'Edit an attached/generated document and create a new revised file. Never invent a local path: use the exact document_scope from the attachment or from create_document. Supported operations: replace_text and append_text for PDF/DOCX/text files; replace_text for PPTX; set_cell, append_row, replace_text for XLSX.',
        'parameters': {
          'type': 'object',
          'properties': {
            'document_scope': {
              'type': 'string',
              'description': 'Exact opaque scope of the source document.'
            },
            'file_name': {
              'type': 'string',
              'description': 'Optional name for the revised copy.'
            },
            'operations': {
              'type': 'array',
              'minItems': 1,
              'items': {
                'type': 'object',
                'properties': {
                  'type': {
                    'type': 'string',
                    'enum': ['replace_text', 'append_text', 'set_cell', 'append_row']
                  },
                  'find': {'type': 'string'},
                  'replace': {'type': 'string'},
                  'replace_all': {'type': 'boolean'},
                  'text': {'type': 'string'},
                  'sheet': {'type': 'string'},
                  'cell': {'type': 'string'},
                  'value': {},
                  'values': {'type': 'array', 'items': {}}
                },
                'required': ['type']
              }
            }
          },
          'required': ['document_scope', 'operations']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'get_stock_price',
        'description': l10n.toolStockDescription,
        'parameters': {
          'type': 'object',
          'properties': {
            'symbol': {
              'type': 'string',
              'description': l10n.toolStockSymbolParam,
            }
          },
          'required': ['symbol']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'get_weather',
        'description': l10n.toolWeatherDescription,
        'parameters': {
          'type': 'object',
          'properties': {
            'city': {
              'type': 'string',
              'description': l10n.toolWeatherCityParam,
            }
          },
          'required': ['city']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'run_python_code',
        'description': l10n.toolPythonDescription,
        'parameters': {
          'type': 'object',
          'properties': {
            'code': {
              'type': 'string',
              'description': l10n.toolPythonCodeParam,
            }
          },
          'required': ['code']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'calculate',
        'description': l10n.toolCalculateDescription,
        'parameters': {
          'type': 'object',
          'properties': {
            'expression': {
              'type': 'string',
              'description': l10n.toolCalculateExpressionParam,
            }
          },
          'required': ['expression']
        }
      }
    },
    {
      'type': 'function',
      'function': {
        'name': 'render_chart',
        'description':
            '${l10n.toolChartDescription} STRICTLY FOR NUMERIC DATA GRAPHS. NEVER use this tool to "draw" objects, pictures, faces, apples, cars, etc. It ONLY renders data visualizations.',
        'parameters': {
          'type': 'object',
          'properties': {
            'type': {
              'type': 'string',
              'enum': ['bar', 'line', 'pie'],
              'description': l10n.toolChartTypeParam,
            },
            'labels': {
              'type': 'array',
              'items': {'type': 'string'},
              'description': l10n.toolChartLabelsParam,
            },
            'data': {
              'type': 'array',
              'items': {'type': 'number'},
              'description': l10n.toolChartDataParam,
            },
            'label': {
              'type': 'string',
              'description': l10n.toolChartLabelParam,
            },
            'title': {
              'type': 'string',
              'description': l10n.toolChartTitleParam,
            }
          },
          'required': ['type', 'labels', 'data', 'label']
        }
      }
    },
  ];
}
