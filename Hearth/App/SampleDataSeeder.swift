import Foundation
import SwiftData

@MainActor
enum SampleDataSeeder {
    static func seedIfNeeded(in context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: AppConfig.hasSeededStarterRecipesKey) else {
            return
        }

        let descriptor = FetchDescriptor<Recipe>()
        let existingCount = (try? context.fetchCount(descriptor)) ?? 0
        guard existingCount == 0 else {
            defaults.set(true, forKey: AppConfig.hasSeededStarterRecipesKey)
            return
        }

        let starterRecipes = makeStarterRecipes()
        for recipe in starterRecipes {
            context.insert(recipe)
        }

        do {
            try context.save()
            defaults.set(true, forKey: AppConfig.hasSeededStarterRecipesKey)
        } catch {
            // Do not set the flag if save failed so seeding can retry safely on next launch.
        }
    }

    private static func makeStarterRecipes() -> [Recipe] {
        [
            buildRecipe(
                title: "Brown Butter Sage Gnocchi",
                summary: "Crisp golden potato gnocchi tossed in nutty browned butter, crackling sage leaves, and aged Parmigiano.",
                prepMinutes: 5,
                cookMinutes: 15,
                servings: 4,
                tags: ["Weeknight", "Vegetarian", "Pasta"],
                isFavorite: true,
                notes: "Do not crowd the skillet—browning the gnocchi in a single layer gives you tender centers and crisp edges.",
                ingredients: [
                    "1 lb shelf-stable potato gnocchi",
                    "4 tbsp unsalted butter",
                    "12 fresh sage leaves",
                    "2 cloves garlic, thinly sliced",
                    "1/2 cup Parmigiano-Reggiano, finely grated",
                    "1/2 lemon, juiced",
                    "1/2 tsp kosher salt",
                    "1/4 tsp freshly cracked black pepper"
                ],
                steps: [
                    "Bring a medium saucepan of salted water to a gentle boil. Add the gnocchi and cook until they float to the surface, about 2 minutes, then drain and reserve 1/4 cup of the cooking water.",
                    "Melt the butter in a wide skillet over medium heat. Swirl occasionally until the foam subsides and the milk solids turn deep golden brown with a toasted hazelnut aroma, about 4 minutes.",
                    "Add the sage leaves and sliced garlic to the browned butter and fry until crisp and fragrant, about 1 minute.",
                    "Toss the drained gnocchi into the skillet in an even layer. Cook undisturbed for 3 minutes until golden on the underside, then stir gently.",
                    "Remove from heat, add a splash of reserved pasta water, lemon juice, salt, pepper, and most of the Parmigiano. Toss until glossy and serve immediately."
                ]
            ),
            buildRecipe(
                title: "Lemon Herb Roast Chicken",
                summary: "Crisp-skinned roast chicken steeped in garlic, thyme, rosemary, and caramelized lemon halves.",
                prepMinutes: 15,
                cookMinutes: 50,
                servings: 4,
                tags: ["Sunday Dinner", "Gluten-Free", "Mains"],
                isFavorite: true,
                notes: "Letting the chicken rest before carving keeps every slice juicy and gives you time to spoon the pan juices over the platter.",
                ingredients: [
                    "1 (4 lb) whole chicken, patted dry",
                    "3 tbsp extra-virgin olive oil",
                    "2 lemons, halved",
                    "1 head garlic, halved crosswise",
                    "1 bunch fresh thyme",
                    "3 sprigs fresh rosemary",
                    "1 1/2 tsp kosher salt",
                    "1/2 tsp black pepper",
                    "1 lb baby Yukon Gold potatoes, halved"
                ],
                steps: [
                    "Preheat the oven to 425°F (220°C) and arrange a rack in the lower third.",
                    "Toss the halved potatoes in a roasting pan with 1 tablespoon olive oil, a pinch of salt, and pepper.",
                    "Rub the chicken all over with the remaining olive oil, salt, and pepper. Tuck two lemon halves, half the garlic head, thyme, and rosemary inside the cavity.",
                    "Nestle the chicken breast-side up on the potatoes along with the remaining lemon and garlic. Roast for 45 minutes until the skin is deeply browned and the thickest part of the thigh reaches 165°F.",
                    "Transfer the chicken to a warm cutting board and let rest for 15 minutes before carving. Spoon the pan juices and roasted garlic over the chicken and potatoes."
                ]
            ),
            buildRecipe(
                title: "Heirloom Tomato & Burrata Tartine",
                summary: "Charred sourdough topped with sweet peak-season tomatoes, torn creamy burrata, basil, and flaky sea salt.",
                prepMinutes: 10,
                cookMinutes: 5,
                servings: 2,
                tags: ["Quick", "Lunch", "Vegetarian"],
                isFavorite: false,
                notes: "Salting the tomatoes a few minutes ahead concentrates their flavor and creates a silky base with olive oil.",
                ingredients: [
                    "2 slices thick-cut sourdough bread",
                    "1 lb heirloom tomatoes, sliced",
                    "8 oz fresh burrata",
                    "2 tbsp extra-virgin olive oil",
                    "1 clove garlic, peeled",
                    "6 fresh basil leaves, torn",
                    "1/2 tsp flaky sea salt",
                    "1/4 tsp cracked black pepper",
                    "1 tsp balsamic glaze"
                ],
                steps: [
                    "Lightly brush both sides of the sourdough slices with olive oil and toast in a cast-iron skillet over medium heat until golden and crisp, about 2 minutes per side.",
                    "Rub the warm surface of each toast gently with the cut clove of garlic.",
                    "Season the tomato slices with flaky salt and let them sit for 5 minutes to draw out a bit of sweet juice.",
                    "Tear the burrata over the warm sourdough, spoon the seasoned tomatoes on top, and scatter with torn basil, black pepper, and a drizzle of olive oil and balsamic glaze."
                ]
            ),
            buildRecipe(
                title: "Cardamom Olive Oil Cake",
                summary: "A tender, citrus-scented everyday cake made with fruity olive oil, warm cardamom, and a crisp sugar crust.",
                prepMinutes: 15,
                cookMinutes: 40,
                servings: 8,
                tags: ["Baking", "Dessert", "Make-Ahead"],
                isFavorite: false,
                notes: "Tastes even better on day two wrapped loosely on the counter.",
                ingredients: [
                    "1 1/2 cups all-purpose flour",
                    "1 cup granulated sugar",
                    "1 1/2 tsp baking powder",
                    "1/2 tsp baking soda",
                    "1 1/2 tsp ground cardamom",
                    "1/2 tsp kosher salt",
                    "3 large eggs, room temperature",
                    "3/4 cup extra-virgin olive oil",
                    "3/4 cup whole milk",
                    "1 orange, zested",
                    "1 tbsp fresh orange juice",
                    "1 tsp vanilla extract"
                ],
                steps: [
                    "Preheat the oven to 350°F (175°C). Grease a 9-inch springform or round cake pan and line the base with parchment paper.",
                    "Whisk together the flour, baking powder, baking soda, cardamom, and salt in a medium bowl.",
                    "In a large bowl, whisk the eggs, sugar, and orange zest until pale and slightly thickened, about 1 minute.",
                    "Stream in the olive oil while whisking, then blend in the milk, orange juice, and vanilla extract.",
                    "Fold the dry ingredients into the wet mixture just until no flour streaks remain. Scrape into the pan and bake for 40 minutes until the top springs back and a tester comes out clean.",
                    "Cool in the pan for 15 minutes before releasing the rim and slicing."
                ]
            )
        ]
    }

    private static func buildRecipe(
        title: String,
        summary: String,
        prepMinutes: Int,
        cookMinutes: Int,
        servings: Int,
        tags: [String],
        isFavorite: Bool,
        notes: String,
        ingredients: [String],
        steps: [String]
    ) -> Recipe {
        let recipe = Recipe(
            title: title,
            summary: summary,
            prepMinutes: prepMinutes,
            cookMinutes: cookMinutes,
            servings: servings,
            tags: tags,
            isFavorite: isFavorite,
            notes: notes,
            sourceName: "Hearth Starter Collection",
            importSource: .sample
        )

        var builtIngredients: [IngredientItem] = []
        for (index, rawLine) in ingredients.enumerated() {
            let parsed = IngredientParser.parse(rawLine)
            let item = IngredientItem(
                rawText: parsed.rawText,
                name: parsed.name,
                quantity: parsed.quantity,
                quantityMax: parsed.quantityMax,
                unit: parsed.unit,
                notes: parsed.notes,
                sortOrder: index,
                recipe: recipe
            )
            builtIngredients.append(item)
        }
        recipe.ingredients = builtIngredients

        var builtSteps: [RecipeStep] = []
        for (index, instruction) in steps.enumerated() {
            let step = RecipeStep(
                stepNumber: index + 1,
                instruction: instruction,
                recipe: recipe
            )
            builtSteps.append(step)
        }
        recipe.steps = builtSteps

        return recipe
    }
}
