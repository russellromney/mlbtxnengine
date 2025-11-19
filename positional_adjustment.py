# ========================================
# POSITIONAL FLEXIBILITY CALCULATOR
# ========================================

class PositionalFlexibilityCalculator:
    
    def __init__(self):
        # Position value indices (baseline defensive scarcity)
        self.position_values = {
            'C': 100,
            'SS': 95,
            'CF': 90,
            '2B': 75,
            '3B': 70,
            'LF': 50,
            'RF': 50,
            '1B': 40,
            'DH': 20
        }
        
        # Thresholds for defensive competency
        self.defensive_tiers = {
            'elite': {'min_percentile': 90, 'multiplier': 1.0},
            'above_avg': {'min_percentile': 75, 'multiplier': 0.85},
            'average': {'min_percentile': 25, 'multiplier': 0.7},
            'below_avg': {'min_percentile': 10, 'multiplier': 0.4},
            'poor': {'min_percentile': 0, 'multiplier': 0.15}
        }
        
        # Weights for position priority
        self.position_weights = {
            'primary': 1.0,
            'secondary': 0.6,
            'tertiary': 0.3
        }
    
    def calculate_flexibility_value(self, player, team_context):
        """
        Main function to calculate positional flexibility value
        
        Args:
            player: Player object with positions, defensive metrics, base WAR
            team_context: TeamContext object with roster info, competitive window
            
        Returns:
            dict with flexibility calculations
        """
        
        # Step 1: Get eligible positions (must meet minimum games threshold)
        eligible_positions = self._get_eligible_positions(player)
        
        if len(eligible_positions) < 2:
            return {
                'flexibility_score': 0,
                'flexibility_war_bonus': 0,
                'total_adjusted_war': player.base_war,
                'message': 'Single position player - no flexibility bonus'
            }
        
        # Step 2: Rank positions by games played
        ranked_positions = self._rank_positions_by_usage(eligible_positions)
        
        # Step 3: Calculate position-specific values
        position_values = {}
        for pos_data in ranked_positions:
            position = pos_data['position']
            defensive_rating = self._calculate_defensive_competency(
                player, 
                position
            )
            position_values[position] = {
                'base_value': self.position_values[position],
                'defensive_rating': defensive_rating,
                'adjusted_value': self.position_values[position] * defensive_rating
            }
        
        # Step 4: Calculate total flexibility score
        flexibility_score = self._calculate_total_flexibility_score(
            position_values,
            ranked_positions
        )
        
        # Step 5: Calculate flexibility premium
        primary_position = ranked_positions[0]['position']
        primary_value = position_values[primary_position]['adjusted_value']
        
        flexibility_premium = (flexibility_score - primary_value) / primary_value
        
        # Step 6: Apply context multipliers
        context_multiplier = self._calculate_context_multiplier(
            player,
            ranked_positions,
            team_context
        )
        
        # Step 7: Calculate WAR bonus (capped at 15% of base WAR)
        adjusted_premium = flexibility_premium * context_multiplier
        flexibility_war_bonus = player.base_war * adjusted_premium * 0.15
        
        # Step 8: Calculate total adjusted WAR
        total_adjusted_war = player.base_war + flexibility_war_bonus
        
        return {
            'flexibility_score': flexibility_score,
            'primary_position_value': primary_value,
            'flexibility_premium_pct': flexibility_premium * 100,
            'context_multiplier': context_multiplier,
            'flexibility_war_bonus': flexibility_war_bonus,
            'total_adjusted_war': total_adjusted_war,
            'position_breakdown': position_values,
            'ranked_positions': ranked_positions
        }
    
    def _get_eligible_positions(self, player):
        """
        Filter positions where player has sufficient recent experience
        
        Requires: 
        - At least 20 games at position in last 2 seasons, OR
        - At least 100 career games at position
        """
        eligible = []
        
        for position, games_data in player.position_history.items():
            recent_games = games_data.get('last_2_years', 0)
            career_games = games_data.get('career', 0)
            
            if recent_games >= 20 or career_games >= 100:
                eligible.append({
                    'position': position,
                    'recent_games': recent_games,
                    'career_games': career_games,
                    'defensive_metrics': games_data.get('defensive_metrics', {})
                })
        
        return eligible
    
    def _rank_positions_by_usage(self, eligible_positions):
        """
        Rank positions by recent usage (primary, secondary, tertiary)
        """
        # Sort by recent games played (last 2 years weighted more)
        ranked = sorted(
            eligible_positions,
            key=lambda x: x['recent_games'],
            reverse=True
        )
        
        # Assign rank labels
        for i, pos in enumerate(ranked):
            if i == 0:
                pos['rank'] = 'primary'
            elif i == 1:
                pos['rank'] = 'secondary'
            elif i == 2:
                pos['rank'] = 'tertiary'
            else:
                # Don't count beyond tertiary
                pos['rank'] = 'additional'
        
        return ranked[:3]  # Only consider top 3 positions
    
    def _calculate_defensive_competency(self, player, position):
        """
        Calculate defensive competency rating for a specific position
        
        Uses weighted average of:
        - OAA (Outs Above Average)
        - DRS (Defensive Runs Saved)  
        - UZR (Ultimate Zone Rating)
        - Statcast metrics (arm strength, reaction time, etc.)
        """
        metrics = player.get_defensive_metrics(position)
        
        # Calculate composite defensive score (0-100 scale)
        if not metrics:
            return 0.7  # Default to average if no data
        
        # Weight recent performance more heavily
        recent_weight = 0.7
        career_weight = 0.3
        
        composite_score = (
            metrics.get('oa_above_avg_recent', 0) * 0.4 +
            metrics.get('drs_recent', 0) * 0.3 +
            metrics.get('uzr_recent', 0) * 0.3
        ) * recent_weight + (
            metrics.get('oa_above_avg_career', 0) * 0.4 +
            metrics.get('drs_career', 0) * 0.3 +
            metrics.get('uzr_career', 0) * 0.3
        ) * career_weight
        
        # Convert to percentile (compare to all players at this position)
        percentile = self._convert_to_percentile(composite_score, position)
        
        # Map percentile to defensive tier multiplier
        for tier, thresholds in self.defensive_tiers.items():
            if percentile >= thresholds['min_percentile']:
                return thresholds['multiplier']
        
        return 0.15  # Poor/emergency
    
    def _convert_to_percentile(self, composite_score, position):
        """
        Convert composite defensive score to percentile among all players
        at that position (would use historical distribution data)
        """
        # This would query a database of all players at this position
        # For now, simplified logic:
        if composite_score >= 10:
            return 90  # Elite
        elif composite_score >= 5:
            return 80  # Above average
        elif composite_score >= -5:
            return 50  # Average
        elif composite_score >= -10:
            return 20  # Below average
        else:
            return 5   # Poor
    
    def _calculate_total_flexibility_score(self, position_values, ranked_positions):
        """
        Calculate weighted flexibility score across all positions
        """
        total_score = 0
        
        for pos_data in ranked_positions:
            position = pos_data['position']
            rank = pos_data['rank']
            
            if rank not in self.position_weights:
                continue
            
            weight = self.position_weights[rank]
            adjusted_value = position_values[position]['adjusted_value']
            
            total_score += adjusted_value * weight
        
        return total_score
    
    def _calculate_context_multiplier(self, player, ranked_positions, team_context):
        """
        Calculate context-based multiplier for flexibility value
        
        Factors:
        - Roster depth at secondary positions
        - Competitive window
        - 40-man roster crunch
        - Injury history of position group
        """
        multiplier = 1.0
        
        # 1. Roster Depth Multiplier
        depth_multiplier = self._calculate_depth_multiplier(
            ranked_positions,
            team_context.depth_chart
        )
        multiplier *= depth_multiplier
        
        # 2. Competitive Window Multiplier
        if team_context.competitive_window == 'win_now':
            multiplier *= 1.2  # Higher value in win-now mode
        elif team_context.competitive_window == 'rebuilding':
            multiplier *= 0.9  # Lower value when rebuilding
        # 'competing' gets 1.0 (no adjustment)
        
        # 3. Roster Crunch Multiplier
        if team_context.forty_man_spots_available < 3:
            multiplier *= 1.25  # Very valuable when roster is tight
        
        # 4. Position Group Injury Risk
        injury_risk = self._calculate_position_group_injury_risk(
            ranked_positions,
            team_context.injury_history
        )
        if injury_risk == 'high':
            multiplier *= 1.3
        elif injury_risk == 'moderate':
            multiplier *= 1.15
        
        # Cap multiplier at reasonable bounds
        multiplier = max(0.5, min(multiplier, 2.0))
        
        return multiplier
    
    def _calculate_depth_multiplier(self, ranked_positions, depth_chart):
        """
        Calculate multiplier based on team's depth at player's positions
        """
        total_depth_score = 0
        positions_evaluated = 0
        
        for pos_data in ranked_positions:
            position = pos_data['position']
            
            if position == pos_data['rank'] == 'primary':
                # Don't heavily weight primary position depth
                continue
            
            depth = depth_chart.get_depth_at_position(position)
            
            # Score depth: fewer quality players = higher multiplier
            if depth['starter_war'] < 2.0:
                depth_score = 1.5  # Weak starter
            elif depth['starter_war'] < 3.0:
                depth_score = 1.2  # Average starter
            else:
                depth_score = 0.9  # Strong starter
            
            # Also consider backup quality
            if depth['backup_war'] < 0.5:
                depth_score *= 1.2  # Weak backup
            
            total_depth_score += depth_score
            positions_evaluated += 1
        
        if positions_evaluated == 0:
            return 1.0
        
        return total_depth_score / positions_evaluated
    
    def _calculate_position_group_injury_risk(self, ranked_positions, injury_history):
        """
        Calculate injury risk for the position group
        """
        high_risk_positions = 0
        
        for pos_data in ranked_positions:
            position = pos_data['position']
            
            # Check team's injury history at this position
            recent_injuries = injury_history.get_position_il_days(
                position,
                last_n_years=2
            )
            
            if recent_injuries > 200:  # More than 200 IL days in last 2 years
                high_risk_positions += 1
        
        if high_risk_positions >= 2:
            return 'high'
        elif high_risk_positions == 1:
            return 'moderate'
        else:
            return 'low'


# ========================================
# SUPPORTING DATA STRUCTURES
# ========================================

class Player:
    def __init__(self, name, base_war):
        self.name = name
        self.base_war = base_war
        self.position_history = {}
        # Example structure:
        # {
        #     'SS': {
        #         'last_2_years': 150,
        #         'career': 450,
        #         'defensive_metrics': {
        #             'oa_above_avg_recent': 8,
        #             'drs_recent': 6,
        #             'uzr_recent': 5.2,
        #             'oa_above_avg_career': 12,
        #             'drs_career': 15,
        #             'uzr_career': 18.5
        #         }
        #     }
        # }
    
    def get_defensive_metrics(self, position):
        return self.position_history.get(position, {}).get('defensive_metrics', {})


class TeamContext:
    def __init__(self, competitive_window, depth_chart, injury_history, forty_man_spots):
        self.competitive_window = competitive_window  # 'win_now', 'competing', 'rebuilding'
        self.depth_chart = depth_chart
        self.injury_history = injury_history
        self.forty_man_spots_available = forty_man_spots


class DepthChart:
    def __init__(self):
        self.positions = {}
    
    def get_depth_at_position(self, position):
        """
        Returns dict with starter and backup WAR projections
        """
        return self.positions.get(position, {
            'starter_war': 0,
            'backup_war': 0
        })


class InjuryHistory:
    def __init__(self):
        self.position_il_days = {}
    
    def get_position_il_days(self, position, last_n_years=2):
        """
        Returns total IL days at position over last N years
        """
        return self.position_il_days.get(position, 0)


# ========================================
# USAGE EXAMPLE
# ========================================

def example_usage():
    # Create player (utility infielder)
    player = Player(name="Utility Guy", base_war=2.5)
    player.position_history = {
        'SS': {
            'last_2_years': 90,
            'career': 280,
            'defensive_metrics': {
                'oa_above_avg_recent': 2,
                'drs_recent': 3,
                'uzr_recent': 1.5,
                'oa_above_avg_career': 8,
                'drs_career': 10,
                'uzr_career': 7.2
            }
        },
        '2B': {
            'last_2_years': 60,
            'career': 150,
            'defensive_metrics': {
                'oa_above_avg_recent': 8,
                'drs_recent': 7,
                'uzr_recent': 6.8,
                'oa_above_avg_career': 15,
                'drs_career': 12,
                'uzr_career': 14.5
            }
        },
        '3B': {
            'last_2_years': 25,
            'career': 100,
            'defensive_metrics': {
                'oa_above_avg_recent': 0,
                'drs_recent': 1,
                'uzr_recent': -0.5,
                'oa_above_avg_career': 3,
                'drs_career': 5,
                'uzr_career': 4.2
            }
        }
    }
    
    # Create team context
    depth_chart = DepthChart()
    depth_chart.positions = {
        'SS': {'starter_war': 3.5, 'backup_war': 0.8},
        '2B': {'starter_war': 1.5, 'backup_war': 0.2},  # Weak at 2B
        '3B': {'starter_war': 4.0, 'backup_war': 1.2}
    }
    
    injury_history = InjuryHistory()
    injury_history.position_il_days = {
        'SS': 180,
        '2B': 250,  # Lots of injuries at 2B recently
        '3B': 60
    }
    
    team_context = TeamContext(
        competitive_window='win_now',
        depth_chart=depth_chart,
        injury_history=injury_history,
        forty_man_spots=2
    )
    
    # Calculate flexibility value
    calculator = PositionalFlexibilityCalculator()
    result = calculator.calculate_flexibility_value(player, team_context)
    
    # Print results
    print(f"Player: {player.name}")
    print(f"Base WAR: {result['total_adjusted_war'] - result['flexibility_war_bonus']:.2f}")
    print(f"Flexibility Score: {result['flexibility_score']:.1f}")
    print(f"Flexibility Premium: {result['flexibility_premium_pct']:.1f}%")
    print(f"Context Multiplier: {result['context_multiplier']:.2f}x")
    print(f"Flexibility WAR Bonus: +{result['flexibility_war_bonus']:.2f}")
    print(f"Total Adjusted WAR: {result['total_adjusted_war']:.2f}")
    print("\nPosition Breakdown:")
    for pos, values in result['position_breakdown'].items():
        print(f"  {pos}: {values['adjusted_value']:.1f} (defense rating: {values['defensive_rating']:.2f})")


if __name__ == "__main__":
    example_usage()