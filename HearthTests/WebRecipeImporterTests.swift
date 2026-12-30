import XCTest
@testable import Hearth

final class WebRecipeImporterTests: XCTestCase {

    private let sampleURL = URL(string: "https://www.seriouseats.com/classic-margherita-pizza")!

    // MARK: - JSON-LD Direct Recipe, @graph & Array @type

    func testParseDirectJSONLDRecipe() throws {
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@context": "https://schema.org",
            "@type": "Recipe",
            "name": "Classic Margherita Pizza &amp; Basil",
            "description": "Crisp blistered crust with sweet San Marzano tomatoes.",
            "prepTime": "PT20M",
            "cookTime": "PT15M",
            "recipeYield": "4 servings",
            "recipeCategory": "Dinner, Pizza",
            "recipeCuisine": "Italian",
            "publisher": {
              "@type": "Organization",
              "name": "Serious Eats"
            },
            "recipeIngredient": [
              "1½ cups 00 flour",
              "2 cloves garlic, minced",
              "1 (14 oz) can crushed tomatoes"
            ],
            "recipeInstructions": [
              { "@type": "HowToStep", "text": "1. Preheat the oven and baking steel to 500&deg;F." },
              { "@type": "HowToStep", "text": "2. Stretch the dough, top with sauce, and bake for 8 minutes." }
            ]
          }
          </script>
        </head>
        <body></body>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.title, "Classic Margherita Pizza & Basil")
        XCTAssertEqual(draft.summary, "Crisp blistered crust with sweet San Marzano tomatoes.")
        XCTAssertEqual(draft.prepMinutes, 20)
        XCTAssertEqual(draft.cookMinutes, 15)
        XCTAssertEqual(draft.servings, 4)
        XCTAssertEqual(draft.sourceName, "Serious Eats")
        XCTAssertEqual(draft.sourceURL, sampleURL.absoluteString)
        XCTAssertEqual(draft.importSource, .webURL)
        XCTAssertNil(draft.imageData)

        XCTAssertEqual(draft.tags, ["Dinner", "Pizza", "Italian"])
        XCTAssertEqual(draft.ingredients.count, 3)
        XCTAssertEqual(draft.ingredients[0].quantity ?? 0, 1.5, accuracy: 0.001)
        XCTAssertEqual(draft.ingredients[0].unit, "cup")
        XCTAssertEqual(draft.ingredients[0].name, "00 flour")
        XCTAssertEqual(draft.ingredients[1].notes, "minced")

        XCTAssertEqual(draft.steps, [
            "Preheat the oven and baking steel to 500°F.",
            "Stretch the dough, top with sauce, and bake for 8 minutes."
        ])
    }

    func testParseGraphWrapperAndHostFallbackSourceName() throws {
        let html = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@context": "https://schema.org",
            "@graph": [
              { "@type": "WebPage", "name": "Blog Page" },
              {
                "@type": "Recipe",
                "name": "Brown Butter Chocolate Chip Cookies",
                "prepTime": "PT15M",
                "totalTime": "PT45M",
                "recipeYield": 24,
                "recipeIngredient": ["2 cups flour", "1 cup butter"],
                "recipeInstructions": ["Brown the butter.", "Fold in dry ingredients and bake."]
              }
            ]
          }
          </script>
        </head>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.title, "Brown Butter Chocolate Chip Cookies")
        XCTAssertEqual(draft.prepMinutes, 15)
        XCTAssertEqual(draft.cookMinutes, 30)
        XCTAssertEqual(draft.servings, 24)
        XCTAssertEqual(draft.sourceName, "seriouseats.com")
        XCTAssertEqual(draft.ingredients.count, 2)
        XCTAssertEqual(draft.steps, ["Brown the butter.", "Fold in dry ingredients and bake."])
    }

    func testParseArrayRecipeType() throws {
        let html = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@context": "https://schema.org",
            "@type": ["NewsArticle", "Recipe"],
            "name": "Weeknight Shakshuka",
            "recipeYield": ["6 servings", "6"],
            "recipeIngredient": ["6 large eggs"],
            "recipeInstructions": "Simmer tomatoes with spices.\\nCrack eggs into wells and cover."
          }
          </script>
        </head>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.title, "Weeknight Shakshuka")
        XCTAssertEqual(draft.servings, 6)
        XCTAssertEqual(draft.steps, [
            "Simmer tomatoes with spices.",
            "Crack eggs into wells and cover."
        ])
    }

    // MARK: - Instructions: HowToSection & Plain-String HTML

    func testParseHowToSectionInstructions() throws {
        let html = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Lemon Tart",
            "recipeInstructions": [
              {
                "@type": "HowToSection",
                "name": "Crust",
                "itemListElement": [
                  { "@type": "HowToStep", "text": "Press crumbs into a tart pan." },
                  { "@type": "HowToStep", "text": "Bake for 10 minutes until set." }
                ]
              },
              {
                "@type": "HowToSection",
                "name": "Curd",
                "itemListElement": [
                  { "@type": "HowToStep", "text": "Whisk lemon juice, eggs, and sugar over low heat." }
                ]
              }
            ]
          }
          </script>
        </head>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.steps, [
            "Press crumbs into a tart pan.",
            "Bake for 10 minutes until set.",
            "Whisk lemon juice, eggs, and sugar over low heat."
        ])
    }

    func testParsePlainStringHTMLInstructions() throws {
        let html = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Simple Vinaigrette",
            "recipeInstructions": "<p>Step 1: Whisk vinegar and mustard.</p><p>Step 2: Slowly stream in olive oil.</p>"
          }
          </script>
        </head>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.steps, [
            "Whisk vinegar and mustard.",
            "Slowly stream in olive oil."
        ])
    }

    // MARK: - ISO-8601 Duration Parsing

    func testParseISO8601Duration() {
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("P0DT1H30M"), 90)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("PT45M"), 45)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("PT2H"), 120)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("P1DT2H15M"), 1575)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("PT1.5H"), 90)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("PT30S"), 1)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("  pt20m  "), 20)

        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration(""), 0)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("45 minutes"), 0)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("P"), 0)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("T30M"), 0)
        XCTAssertEqual(WebRecipeImporter.parseISO8601Duration("invalid"), 0)
    }

    // MARK: - Yield & Tag Deduplication

    func testRecipeYieldVariantsAndTagDeduplication() throws {
        let stringYieldHTML = """
        <script type="application/ld+json">
        {
          "@type": "Recipe",
          "name": "Banana Bread",
          "recipeYield": "Makes 10 slices",
          "recipeCategory": ["Breakfast", "Baking"],
          "recipeCuisine": ["American", "breakfast"]
        }
        </script>
        """
        let draftA = try XCTUnwrap(WebRecipeImporter.parseHTML(stringYieldHTML, sourceURL: sampleURL))
        XCTAssertEqual(draftA.servings, 10)
        XCTAssertEqual(draftA.tags, ["Breakfast", "Baking", "American"])

        let defaultYieldHTML = """
        <script type="application/ld+json">
        {
          "@type": "Recipe",
          "name": "Quick Toast"
        }
        </script>
        """
        let draftB = try XCTUnwrap(WebRecipeImporter.parseHTML(defaultYieldHTML, sourceURL: sampleURL))
        XCTAssertEqual(draftB.servings, 4)
    }

    // MARK: - Image Extraction

    func testExtractImageURLFromImageObjectArrayAndOpenGraph() {
        let imageObjectHTML = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Roast Chicken",
            "image": {
              "@type": "ImageObject",
              "url": "https://cdn.example.com/images/roast-chicken.jpg"
            }
          }
          </script>
        </head>
        </html>
        """
        XCTAssertEqual(
            WebRecipeImporter.extractImageURL(from: imageObjectHTML, sourceURL: sampleURL),
            URL(string: "https://cdn.example.com/images/roast-chicken.jpg")
        )

        let contentURLArrayHTML = """
        <html>
        <head>
          <script type="application/ld+json">
          {
            "@type": "Recipe",
            "name": "Apple Pie",
            "image": [
              { "@type": "ImageObject", "contentUrl": "/assets/apple-pie.jpg" }
            ]
          }
          </script>
        </head>
        </html>
        """
        XCTAssertEqual(
            WebRecipeImporter.extractImageURL(from: contentURLArrayHTML, sourceURL: sampleURL),
            URL(string: "https://www.seriouseats.com/assets/apple-pie.jpg")
        )

        let ogImageHTML = """
        <html>
        <head>
          <meta property="og:image" content="//cdn.example.com/og-hero.jpg">
        </head>
        </html>
        """
        XCTAssertEqual(
            WebRecipeImporter.extractImageURL(from: ogImageHTML, sourceURL: sampleURL),
            URL(string: "https://cdn.example.com/og-hero.jpg")
        )

        let noImageHTML = "<html><head><title>Plain Page</title></head><body></body></html>"
        XCTAssertNil(WebRecipeImporter.extractImageURL(from: noImageHTML, sourceURL: sampleURL))
    }

    // MARK: - HTML Entity Decoding

    func testDecodeHTMLEntities() {
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("Mac &amp; Cheese &mdash; Chef&#39;s Favorite"),
            "Mac & Cheese — Chef's Favorite"
        )
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("1&frac12; cups &frac34; tsp at 400&deg;F"),
            "1½ cups ¾ tsp at 400°F"
        )
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("Simmer 10&#x2013;12 min &#x2014; &ldquo;al dente&rdquo;"),
            "Simmer 10–12 min — “al dente”"
        )
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("Salt&nbsp;&lt;pepper&gt;&nbsp;&quot;fresh&quot;&nbsp;&apos;herbs&apos;"),
            "Salt <pepper> \"fresh\" 'herbs'"
        )
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("Leave &unknownentity; intact"),
            "Leave &unknownentity; intact"
        )
        XCTAssertEqual(
            WebRecipeImporter.decodeHTMLEntities("Plain text without entities"),
            "Plain text without entities"
        )
    }

    // MARK: - OpenGraph Fallback & Nil Return

    func testOpenGraphFallbackWhenJSONLDMissing() throws {
        let html = """
        <!DOCTYPE html>
        <html>
        <head>
          <meta property="og:title" content="Rosemary Sea Salt Focaccia &amp; Olive Oil">
          <meta property="og:description" content="Crisp golden edges with an airy crumb.">
          <meta property="og:site_name" content="King Arthur Baking">
        </head>
        <body><p>Recipe body</p></body>
        </html>
        """

        let draft = try XCTUnwrap(WebRecipeImporter.parseHTML(html, sourceURL: sampleURL))
        XCTAssertEqual(draft.title, "Rosemary Sea Salt Focaccia & Olive Oil")
        XCTAssertEqual(draft.summary, "Crisp golden edges with an airy crumb.")
        XCTAssertEqual(draft.sourceName, "King Arthur Baking")
        XCTAssertEqual(draft.sourceURL, sampleURL.absoluteString)
        XCTAssertEqual(draft.importSource, .webURL)
        XCTAssertEqual(draft.servings, 4)
        XCTAssertEqual(draft.prepMinutes, 0)
        XCTAssertEqual(draft.cookMinutes, 0)
        XCTAssertTrue(draft.ingredients.isEmpty)
        XCTAssertTrue(draft.steps.isEmpty)
    }

    func testReturnsNilWhenNeitherRecipeNorOGTitleExists() {
        let bareHTML = "<html><head></head><body><p>Just a paragraph with no metadata.</p></body></html>"
        XCTAssertNil(WebRecipeImporter.parseHTML(bareHTML, sourceURL: sampleURL))

        let nonRecipeJSONLD = """
        <html>
        <head>
          <script type="application/ld+json">
          { "@context": "https://schema.org", "@type": "Organization", "name": "Hearth Kitchen" }
          </script>
        </head>
        <body></body>
        </html>
        """
        XCTAssertNil(WebRecipeImporter.parseHTML(nonRecipeJSONLD, sourceURL: sampleURL))
    }
}
